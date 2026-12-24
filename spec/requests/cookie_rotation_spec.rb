require "rails_helper"

RSpec.describe "Cookie rotation", type: :request do
  def legacy_key_generator
    ActiveSupport::KeyGenerator.new(
      Rails.application.secret_key_base,
      iterations: 1000,
      hash_digest_class: OpenSSL::Digest::SHA1
    )
  end

  def legacy_encrypted_cookie(value)
    key_len = ActiveSupport::MessageEncryptor.key_len("aes-256-cbc")
    encryptor = ActiveSupport::MessageEncryptor.new(
      legacy_key_generator.generate_key(
        Rails.application.config.action_dispatch.encrypted_cookie_salt,
        key_len
      ),
      legacy_key_generator.generate_key(
        Rails.application.config.action_dispatch.encrypted_signed_cookie_salt
      ),
      cipher: "aes-256-cbc",
      serializer: ActiveSupport::MessageEncryptor::NullSerializer
    )

    encryptor.encrypt_and_sign(ActiveSupport::JSON.encode(value))
  end

  def legacy_signed_cookie(value)
    verifier = ActiveSupport::MessageVerifier.new(
      legacy_key_generator.generate_key(
        Rails.application.config.action_dispatch.signed_cookie_salt
      ),
      digest: "SHA1",
      serializer: ActiveSupport::MessageEncryptor::NullSerializer
    )

    verifier.generate(ActiveSupport::JSON.encode(value))
  end

  it "keeps a session issued with SHA1 AES-CBC cookies" do
    user = FactoryBot.create(:user)
    cookies["_shay-parties_session"] = legacy_encrypted_cookie(
      "session_id" => SecureRandom.hex(16),
      "warden.user.user.key" => User.serialize_into_session(user)
    )

    get hosted_events_path

    expect(response).to have_http_status(:ok)
    expect(response).not_to redirect_to(new_user_session_path)
  end

  it "reads a signed cookie issued with the SHA1 key generator" do
    cookies["legacy_signed"] = legacy_signed_cookie("still-valid")

    get root_path

    expect(response).to have_http_status(:ok)
    expect(request.cookie_jar.signed["legacy_signed"]).to eq("still-valid")
  end

  it "verifies Active Storage signed ids issued with the SHA1 key generator" do
    blob = ActiveStorage::Blob.create_and_upload!(
      io: file_fixture("test_image.png").open,
      filename: "test_image.png",
      content_type: "image/png"
    )
    legacy_verifier = ActiveSupport::MessageVerifier.new(
      legacy_key_generator.generate_key("ActiveStorage"),
      digest: "SHA1",
      serializer: :marshal
    )
    signed_id = legacy_verifier.generate(
      blob.id,
      purpose: ActiveStorage::Blob.combine_signed_id_purposes(:blob_id)
    )

    expect(ActiveStorage::Blob.find_signed(signed_id)).to eq(blob)
  end
end
