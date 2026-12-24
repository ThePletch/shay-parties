Rails.application.config.before_initialize do |app|
  app.message_verifiers.rotate(
    secret_generator: lambda { |salt, secret_key_base: app.secret_key_base|
      ActiveSupport::KeyGenerator.new(
        secret_key_base,
        iterations: 1000,
        hash_digest_class: OpenSSL::Digest::SHA1
      ).generate_key(salt)
    },
    digest: "SHA1",
    serializer: :marshal
  )
end
