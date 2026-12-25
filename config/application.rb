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
    config.header_photo_max_byte_size = 10.megabytes
    config.action_view.button_to_generates_button_tag = true

    config.action_controller.per_form_csrf_tokens = true
    config.action_controller.forgery_protection_origin_check = true
    config.ssl_options = { hsts: { subdomains: true } }

    config.active_record.cache_versioning = true
    config.action_dispatch.use_authenticated_cookie_encryption = true
    config.active_support.use_authenticated_message_encryption = true
    config.action_controller.default_protect_from_forgery = true
    config.action_view.form_with_generates_ids = true

    config.action_view.default_enforce_utf8 = false
    config.action_dispatch.use_cookies_with_metadata = true
    config.action_mailer.delivery_job = "ActionMailer::MailDeliveryJob"
    config.active_record.collection_cache_versioning = true

    config.active_record.has_many_inversing = true
    config.active_job.retry_jitter = 0.15
    config.action_dispatch.cookies_same_site_protection = :lax
    config.action_dispatch.ssl_default_redirect_status = 308
    config.action_view.preload_links_header = true
    config.active_storage.queues.analysis = nil
    config.active_storage.queues.purge = nil
    config.action_mailbox.queues.incineration = nil
    config.action_mailbox.queues.routing = nil
    config.action_mailer.deliver_later_queue_name = nil
    ActiveSupport.utc_to_local_returns_utc_offset_times = true

    config.action_dispatch.default_headers = {
      "X-Frame-Options" => "SAMEORIGIN",
      "X-XSS-Protection" => "0",
      "X-Content-Type-Options" => "nosniff",
      "X-Permitted-Cross-Domain-Policies" => "none",
      "Referrer-Policy" => "strict-origin-when-cross-origin"
    }
    config.action_view.apply_stylesheet_media_default = false
    config.active_support.hash_digest_class = OpenSSL::Digest::SHA256
    config.active_support.key_generator_hash_digest_class = OpenSSL::Digest::SHA256
    config.active_support.executor_around_test_case = true
    config.action_mailer.smtp_timeout = 5
    config.active_storage.video_preview_arguments =
      "-vf 'select=eq(n\\,0)+eq(key\\,1)+gt(scene\\,0.015),loop=loop=-1:size=2,trim=start_frame=1'" \
      " -frames:v 1 -f image2"
    config.active_storage.variant_processor = :mini_magick
    config.active_storage.multiple_file_field_include_hidden = true
    config.active_record.verify_foreign_keys_for_fixtures = true
    config.active_record.partial_inserts = false
    config.active_record.automatic_scope_inversing = true
    config.action_controller.action_on_open_redirect = :raise

    config.precompile_filter_parameters = true
    config.dom_testing_default_html_version = defined?(Nokogiri::HTML5) ? :html5 : :html4
    config.log_file_size = 100 * 1024 * 1024 if Rails.env.local?

    config.active_record.run_commit_callbacks_on_first_saved_instances_in_transaction = false
    config.active_record.sqlite3_adapter_strict_strings_by_default = true
    config.active_record.query_log_tags_format = :sqlcommenter
    config.active_record.raise_on_assign_to_attr_readonly = true
    config.active_record.before_committed_on_all_records = true
    config.active_record.default_column_serializer = nil
    config.active_record.encryption.hash_digest_class = OpenSSL::Digest::SHA256
    config.active_record.encryption.support_sha1_for_non_deterministic_encryption = false
    config.active_record.marshalling_format_version = 7.1
    config.active_record.run_after_transaction_callbacks_in_order_defined = true
    config.active_record.generate_secure_token_on = :initialize
    config.action_dispatch.debug_exception_log_level = :error
    config.active_support.cache_format_version = 7.1
    config.active_support.message_serializer = :json_allow_marshal
    config.active_support.use_message_serializer_for_metadata = true
    config.active_support.raise_on_invalid_cache_expiration_time = true

    require "action_view/helpers"
    config.action_view.sanitizer_vendor = Rails::HTML::Sanitizer.best_supported_vendor
    config.action_text.sanitizer_vendor = Rails::HTML::Sanitizer.best_supported_vendor

    config.active_storage.web_image_content_types = %w( image/png image/jpeg image/gif image/webp )
    config.active_record.postgresql_adapter_decode_dates = true
    config.active_record.validate_migration_timestamps = true

    config.after_initialize do
      ActiveSupport.on_load(:active_job) do
        self.enqueue_after_transaction_commit = true
      end
    end

    console do
      require "irb"
      IRB::ExtendCommandBundle.include CoreExtensions::ConsoleMethods
    end
  end
end
