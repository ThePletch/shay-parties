require "rails_helper"

RSpec.describe HealthCheckLogSilencer do
  let(:app) { ->(_env) { Rails.logger.info("inside request"); [200, {}, ["ok"]] } }
  let(:middleware) { described_class.new(app, path: "/health") }

  it "drops logs for requests to the configured path" do
    log_output = StringIO.new
    original_logger = Rails.logger
    Rails.logger = ActiveSupport::Logger.new(log_output)

    middleware.call("PATH_INFO" => "/health")

    expect(log_output.string).to be_empty
  ensure
    Rails.logger = original_logger
  end

  it "keeps logs for requests to other paths" do
    log_output = StringIO.new
    original_logger = Rails.logger
    Rails.logger = ActiveSupport::Logger.new(log_output)

    middleware.call("PATH_INFO" => "/")

    expect(log_output.string).to include("inside request")
  ensure
    Rails.logger = original_logger
  end
end
