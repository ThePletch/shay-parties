require Rails.root.join("lib/health_check_log_silencer")

Rails.application.config.middleware.insert_before(
  Rails::Rack::Logger,
  HealthCheckLogSilencer,
  path: "/health"
)
