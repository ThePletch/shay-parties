Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src :self
    policy.base_uri :self
    policy.form_action :self
    policy.object_src :none
    policy.frame_ancestors :self
    policy.frame_src "https://challenges.cloudflare.com"
    policy.font_src :self, "https://fonts.gstatic.com"
    policy.script_src :self, "https://challenges.cloudflare.com", -> { ContentSecurityPolicySources.vite_dev_http_origins }
    policy.style_src :self, :unsafe_inline, "https://fonts.googleapis.com", -> { ContentSecurityPolicySources.vite_dev_http_origins }
    policy.img_src :self, :blob, "https://secure.gravatar.com", -> { ContentSecurityPolicySources.active_storage_s3_origins }, -> { ContentSecurityPolicySources.vite_dev_http_origins }
    policy.connect_src :self, "https://challenges.cloudflare.com", -> { ContentSecurityPolicySources.active_storage_s3_origins }, -> { ContentSecurityPolicySources.vite_dev_connect_origins }
  end

  config.content_security_policy_nonce_generator = ->(_request) { SecureRandom.base64(16) }
  config.content_security_policy_nonce_directives = %w[script-src]
end

module ContentSecurityPolicySources
  module_function

  def active_storage_s3_origins
    bucket = ENV["ACTIVE_STORAGE_S3_BUCKET"].presence
    region = ENV["ACTIVE_STORAGE_S3_REGION"].presence
    return [] unless bucket && region

    [
      "https://#{bucket}.s3.dualstack.#{region}.amazonaws.com",
      "https://#{bucket}.s3.#{region}.amazonaws.com"
    ]
  end

  def vite_dev_http_origins
    return [] unless Rails.env.development?

    vite_dev_origins(websocket: false)
  end

  def vite_dev_connect_origins
    return [] unless Rails.env.development?

    vite_dev_origins(websocket: true)
  end

  def vite_dev_origins(websocket:)
    config = ViteRuby.config
    hosts = [config.host, "localhost", "127.0.0.1"].uniq
    http_origins = hosts.map { |host| "#{config.protocol}://#{host}:#{config.port}" }
    return http_origins unless websocket

    ws_protocol = config.https ? "wss" : "ws"
    http_origins + hosts.map { |host| "#{ws_protocol}://#{host}:#{config.port}" }
  end
end
