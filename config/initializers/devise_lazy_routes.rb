# Rails 8 draws routes on the first request, after Warden has already copied
# an unconfigured manager. Devise configures Warden while routes are drawn,
# so that first request never sees the user scope.
# https://github.com/heartcombo/devise/issues/5752
class DeviseLazyRoutes
  def initialize(app)
    @app = app
  end

  def call(env)
    Rails.application.reload_routes_unless_loaded
    @app.call(env)
  end
end

Rails.application.config.middleware.insert_before Warden::Manager, DeviseLazyRoutes
