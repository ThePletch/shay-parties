require "rails_helper"

RSpec.describe "Content Security Policy", type: :request do
  it "includes a Content-Security-Policy header on a normal page response" do
    get root_path

    expect(response).to have_http_status(:ok)
    policy = response.headers["Content-Security-Policy"]
    expect(policy).to be_present
    expect(policy).not_to include("unsafe-inline")
    expect(policy).not_to include("unsafe-eval")
  end
end
