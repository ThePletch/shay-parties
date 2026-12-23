class HealthCheckLogSilencer
  def initialize(app, path:)
    @app = app
    @path = path
  end

  def call(env)
    if env["PATH_INFO"] == @path
      Rails.logger.silence { @app.call(env) }
    else
      @app.call(env)
    end
  end
end
