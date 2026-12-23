require "rails_helper"

RSpec.describe "Health check", type: :request do
  it "returns 200 from the dedicated health endpoint" do
    get "/health"

    expect(response).to have_http_status(:ok)
  end

  it "does not write request logs for the health endpoint" do
    log_output = StringIO.new
    original_logger = Rails.logger
    Rails.logger = ActiveSupport::TaggedLogging.new(ActiveSupport::Logger.new(log_output))

    get "/health"
    get "/"

    expect(log_output.string).not_to include('Started GET "/health"')
    expect(log_output.string).to include('Started GET "/"')
  ensure
    Rails.logger = original_logger
  end
end
