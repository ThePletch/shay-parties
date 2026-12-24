# frozen_string_literal: true

require "base64"
require "json"
require "tempfile"

require "aws-sdk-s3"
require "image_processing/mini_magick"

module ImageTransform
  ALLOWED_OPERATIONS = %w[resize crop].freeze
  IGNORED_TRANSFORMATIONS = %w[format].freeze
  IDENTIFY_HEADER_BYTES = 256
  AVIF_BRANDS = %w[avif avis].freeze
  HEIC_BRANDS = %w[heic heix hevc hevx heim heis hevm hevs].freeze
  HEIF_BRANDS = %w[mif1 msf1].freeze
  IMAGEMAGICK_POLICY_DIR = File.expand_path("imagemagick", __dir__)

  module_function

  def apply(bucket:, source_key:, transformations:, content_type: nil)
    operations = build_operations(transformations)
    s3 = Aws::S3::Client.new

    Tempfile.create(["source", File.extname(source_key)]) do |source_file|
      s3.get_object(bucket: bucket, key: source_key, response_target: source_file.path)

      identified_type = identify_content_type(source_file.path)
      unless identified_type
        raise ArgumentError, "unsupported image type"
      end

      output = transform_file(source_file.path, operations, identified_type)

      {
        statusCode: 200,
        body: Base64.strict_encode64(File.binread(output.path)),
        contentType: output_content_type(output_format(identified_type))
      }
    end
  end

  def transform_file(source_path, operations, content_type)
    format = output_format(content_type)

    ImageProcessing::MiniMagick
      .source(source_path)
      .loader(page: 0)
      .convert(format)
      .apply(operations)
      .call
  end

  def build_operations(transformations)
    transformations.each_with_object([]) do |(name, argument), list|
      operation = name.to_s
      next if IGNORED_TRANSFORMATIONS.include?(operation)
      unless ALLOWED_OPERATIONS.include?(operation)
        raise ArgumentError, "unsupported transformation: #{operation}"
      end
      next if argument.nil? || argument == ""
      unless argument.is_a?(String)
        raise ArgumentError, "invalid transformation argument"
      end

      list << [operation.to_sym, argument]
    end
  end

  def identify_content_type(path)
    header = File.binread(path, IDENTIFY_HEADER_BYTES)
    return if header.nil? || header.empty?

    if header.start_with?("\xFF\xD8\xFF".b)
      "image/jpeg"
    elsif header.start_with?("\x89PNG\r\n\x1A\n".b)
      "image/png"
    elsif header.start_with?("GIF87a") || header.start_with?("GIF89a")
      "image/gif"
    elsif header.bytesize >= 12 && header.start_with?("RIFF") && header.byteslice(8, 4) == "WEBP"
      "image/webp"
    else
      iso_bmff_content_type(header)
    end
  end

  def iso_bmff_content_type(header)
    brands = iso_bmff_brands(header)
    return if brands.empty?

    if brands.intersect?(AVIF_BRANDS)
      "image/avif"
    elsif brands.intersect?(HEIC_BRANDS)
      "image/heic"
    elsif brands.intersect?(HEIF_BRANDS)
      "image/heif"
    end
  end

  def iso_bmff_brands(header)
    return [] unless header.bytesize >= 16 && header.byteslice(4, 4) == "ftyp"

    box_size = header.byteslice(0, 4).unpack1("N")
    limit = header.bytesize
    limit = box_size if box_size >= 16 && box_size < limit

    brands = [header.byteslice(8, 4)]
    offset = 16
    while offset + 4 <= limit
      brands << header.byteslice(offset, 4)
      offset += 4
    end
    brands
  end

  def output_format(content_type)
    if %w[image/png image/gif].include?(content_type)
      :png
    else
      :jpg
    end
  end

  def output_content_type(format)
    case format.to_sym
    when :png then "image/png"
    when :gif then "image/gif"
    else "image/jpeg"
    end
  end

  def configure_imagemagick_policy
    configure_path = [
      IMAGEMAGICK_POLICY_DIR,
      *ENV["MAGICK_CONFIGURE_PATH"].to_s.split(File::PATH_SEPARATOR)
    ].reject(&:empty?).uniq.join(File::PATH_SEPARATOR)

    ENV["MAGICK_CONFIGURE_PATH"] = configure_path
    MiniMagick.configure do |config|
      config.cli_env = config.cli_env.merge("MAGICK_CONFIGURE_PATH" => configure_path)
    end
  end
end

ImageTransform.configure_imagemagick_policy

def lambda_handler(event:, context:)
  payload = event.is_a?(String) ? JSON.parse(event) : event

  ImageTransform.apply(
    bucket: payload.fetch("bucket"),
    source_key: payload.fetch("source_key"),
    transformations: payload.fetch("transformations"),
    content_type: payload.fetch("content_type")
  )
rescue StandardError => error
  {
    statusCode: 500,
    body: error.message
  }
end
