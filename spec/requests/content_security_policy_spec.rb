require "rails_helper"

RSpec.describe "Content Security Policy", type: :request do
  it "includes a Content-Security-Policy header on a normal page response" do
    get root_path

    expect(response).to have_http_status(:ok)
    expect(response.headers["Content-Security-Policy"]).to be_present
  end
end
