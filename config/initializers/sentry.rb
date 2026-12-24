Sentry.init do |config|
  config.dsn = ENV["SENTRY_DSN"].presence
  config.enabled_environments = %w[production staging]
  config.breadcrumbs_logger = [:active_support_logger, :http_logger]
end
