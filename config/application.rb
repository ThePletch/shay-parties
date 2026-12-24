require_relative 'boot'

# requires broken out from `rails/all` to avoid loading sprockets (asset pipeline handled by Vite)
require 'active_model/railtie'
require 'active_job/railtie'
require 'active_record/railtie'
require 'active_storage/engine'
require 'action_controller/railtie'
require 'action_mailer/railtie'
require 'action_mailbox/engine'
require 'action_text/engine'
require 'action_view/railtie'
require 'action_cable/engine'
require 'rails/test_unit/railtie'

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module ShayParties
  class Application < Rails::Application
    # Settings in config/environments/* take precedence over those specified here.
    # Application configuration should go into files in config/initializers
    # -- all .rb files in that directory are automatically loaded.
    config.time_zone = "Eastern Time (US & Canada)"
    config.active_record.default_timezone = :local
    config.log_level = :info
    config.force_https_in_direct_uploads_url = false
    config.add_autoload_paths_to_load_path = false
    config.autoload_paths << Rails.root.join('lib')
    config.active_storage.track_variants = true
    config.active_record.belongs_to_required_by_default = true
    config.active_record.belongs_to_required_validates_foreign_key = false
    config.skip_email_confirmation = false
    config.action_view.button_to_generates_button_tag = true
  end
end
