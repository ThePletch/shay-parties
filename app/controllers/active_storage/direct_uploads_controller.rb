class ActiveStorage::DirectUploadsController < ActiveStorage::BaseController
  before_action :authenticate_user!
  before_action :reject_disallowed_direct_upload

  def create
    blob = ActiveStorage::Blob.create_before_direct_upload!(**blob_args)
    render json: direct_upload_json(blob)
  end

  private

  def blob_args
    params.require(:blob).permit(:filename, :byte_size, :checksum, :content_type, metadata: {}).to_h.symbolize_keys
  end

  def direct_upload_json(blob)
    blob.as_json(root: false, methods: :signed_id).merge(direct_upload: {
      url: blob.service_url_for_direct_upload,
      headers: blob.service_headers_for_direct_upload
    })
  end

  def reject_disallowed_direct_upload
    blob = params.require(:blob)
    content_type = blob[:content_type].to_s
    byte_size = blob[:byte_size].to_i

    unless allowed_direct_upload_content_types.include?(content_type)
      head :unprocessable_content
      return
    end

    if byte_size <= 0 || byte_size > Rails.configuration.header_photo_max_byte_size
      head :unprocessable_content
    end
  end

  def allowed_direct_upload_content_types
    Rails.application.config.active_storage.web_image_content_types
  end
end
