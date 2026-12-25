require "rails_helper"

RSpec.describe "Active Storage direct uploads", type: :request do
  def blob_params(filename:, content_type:, byte_size:, io: nil)
    checksum = if io
      Digest::MD5.base64digest(io.tap(&:rewind).read).tap { io.rewind }
    else
      Digest::MD5.base64digest("direct-upload-spec")
    end

    {
      blob: {
        filename: filename,
        content_type: content_type,
        byte_size: byte_size,
        checksum: checksum
      }
    }
  end

  def png_fixture
    file_fixture("test_image.png")
  end

  it "rejects an anonymous direct upload" do
    expect {
      post "/rails/active_storage/direct_uploads",
        params: blob_params(
          filename: "party.png",
          content_type: "image/png",
          byte_size: png_fixture.size,
          io: png_fixture.open
        ),
        as: :json
    }.not_to change(ActiveStorage::Blob, :count)

    expect(response).to have_http_status(:unauthorized)
    expect(response.body).not_to include("direct_upload")
  end

  it "rejects a signed-in upload with a disallowed content type" do
    sign_in FactoryBot.create(:user)

    expect {
      post "/rails/active_storage/direct_uploads",
        params: blob_params(
          filename: "notes.txt",
          content_type: "text/plain",
          byte_size: 12
        ),
        as: :json
    }.not_to change(ActiveStorage::Blob, :count)

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).not_to include("direct_upload")
  end

  it "rejects a signed-in upload above the header photo size limit" do
    sign_in FactoryBot.create(:user)

    expect {
      post "/rails/active_storage/direct_uploads",
        params: blob_params(
          filename: "huge.png",
          content_type: "image/png",
          byte_size: Rails.configuration.header_photo_max_byte_size + 1
        ),
        as: :json
    }.not_to change(ActiveStorage::Blob, :count)

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).not_to include("direct_upload")
  end

  it "issues an upload URL for a signed-in host uploading a web image" do
    sign_in FactoryBot.create(:user)
    fixture = png_fixture.open

    expect {
      post "/rails/active_storage/direct_uploads",
        params: blob_params(
          filename: "party.png",
          content_type: "image/png",
          byte_size: png_fixture.size,
          io: fixture
        ),
        as: :json
    }.to change(ActiveStorage::Blob, :count).by(1)

    expect(response).to have_http_status(:ok)
    body = JSON.parse(response.body)
    expect(body.dig("direct_upload", "url")).to be_present
    expect(body["signed_id"]).to be_present
  end
end
