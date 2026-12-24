Rails.application.config.after_initialize do
  secret_key_base = Rails.application.secret_key_base
  next if secret_key_base.blank?

  sha1_key_generator = ActiveSupport::KeyGenerator.new(
    secret_key_base,
    iterations: 1000,
    hash_digest_class: OpenSSL::Digest::SHA1
  )

  encrypted_cookie_salt = Rails.application.config.action_dispatch.encrypted_cookie_salt
  encrypted_signed_cookie_salt = Rails.application.config.action_dispatch.encrypted_signed_cookie_salt
  signed_cookie_salt = Rails.application.config.action_dispatch.signed_cookie_salt
  cbc_key_len = ActiveSupport::MessageEncryptor.key_len("aes-256-cbc")

  Rails.application.config.action_dispatch.cookies_rotations.tap do |cookies|
    cookies.rotate(
      :encrypted,
      sha1_key_generator.generate_key(encrypted_cookie_salt, cbc_key_len),
      sha1_key_generator.generate_key(encrypted_signed_cookie_salt),
      cipher: "aes-256-cbc"
    )
    cookies.rotate(
      :signed,
      sha1_key_generator.generate_key(signed_cookie_salt)
    )
  end
end
