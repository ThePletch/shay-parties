require "rails_helper"

RSpec.describe "Sentry" do
  it "initializes the SDK for backend exception tracking" do
    expect(Sentry).to be_initialized
    expect(Sentry.configuration.enabled_environments).to eq(%w[production staging])
    expect(Sentry.configuration.breadcrumbs_logger).to eq([:active_support_logger, :http_logger])
  end

  it "does not send events from the test environment" do
    expect(Sentry.configuration.sending_allowed?).to eq(false)
  end

  it "boots and skips reporting when SENTRY_DSN is undefined" do
    expect(ENV["SENTRY_DSN"]).to be_blank
    expect(Sentry.configuration.dsn).to be_nil
    expect(Sentry.capture_exception(RuntimeError.new("dsn missing"))).to be_nil
  end

  it "leaves performance tracing disabled" do
    expect(Sentry.configuration.traces_sample_rate).to be_nil
    expect(Sentry.configuration.tracing_enabled?).to eq(false)
  end
end
