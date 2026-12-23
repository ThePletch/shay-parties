require "rails_helper"

RSpec.describe "HTTPS cookies", type: :request do
  def production_like_app
    ActionDispatch::AssumeSSL.new(
      ActionDispatch::SSL.new(
        Rails.application,
        redirect: { exclude: ->(request) { request.path == "/health" } }
      )
    )
  end

  def set_cookie_headers(response)
    Array(response.headers["Set-Cookie"]).flat_map { |value| value.to_s.split("\n") }
  end

  def cookie_named(response, name)
    set_cookie_headers(response).find { |cookie| cookie.start_with?("#{name}=") }
  end

  it "sets Secure and SameSite=Lax on the session cookie for a production-like HTTPS request" do
    session = ActionDispatch::Integration::Session.new(production_like_app)
    session.https!
    session.get "/"

    cookie = cookie_named(session.response, "_shay-parties_session")

    expect(session.response).to have_http_status(:ok)
    expect(cookie).to be_present
    expect(cookie).to match(/;\s*secure(?:;|$)/i)
    expect(cookie).to match(/;\s*samesite=lax(?:;|$)/i)
  end

  it "does not redirect /health" do
    ssl_app = ActionDispatch::SSL.new(
      Rails.application,
      redirect: { exclude: ->(request) { request.path == "/health" } }
    )
    status, headers, _body = ssl_app.call(
      Rack::MockRequest.env_for("http://localhost/health")
    )

    expect(status).to eq(200)
    expect(headers["Location"] || headers["location"]).to be_nil
  end
end
