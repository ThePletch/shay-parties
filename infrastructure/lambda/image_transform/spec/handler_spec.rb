# frozen_string_literal: true

require "base64"
require "fileutils"
require "rspec"
require "tempfile"
require_relative "../handler"

RSpec.describe "ImageTransform lambda handler" do
  def stub_s3_download(path)
    s3 = instance_double(Aws::S3::Client)
    allow(Aws::S3::Client).to receive(:new).and_return(s3)
    allow(s3).to receive(:get_object) do |response_target:, **|
      FileUtils.cp(path, response_target)
    end
  end

  def invoke(transformations:, content_type: "image/png", source_key: "uploads/test_image.png")
    lambda_handler(
      event: {
        "bucket" => "test-bucket",
        "source_key" => source_key,
        "transformations" => transformations,
        "content_type" => content_type
      },
      context: nil
    )
  end

  it "runs without ActiveSupport" do
    expect(defined?(ActiveSupport)).to be_nil
  end

  it "transforms an image from S3 and returns a base64 body" do
    fixture = File.expand_path("fixtures/test_image.png", __dir__)
    stub_s3_download(fixture)

    result = invoke(
      transformations: {
        "resize" => "100",
        "crop" => "100x50+0+0"
      }
    )

    expect(result[:statusCode]).to eq(200)
    expect(result[:contentType]).to eq("image/png")
    expect(Base64.decode64(result[:body]).bytesize).to be > 0
  end

  it "transforms an AVIF image whose filename is not an image type" do
    fixture = File.expand_path("fixtures/test_image.avif", __dir__)
    stub_s3_download(fixture)

    result = invoke(
      transformations: {
        "format" => "jpg",
        "resize" => "100",
        "crop" => "100x50+0+0"
      },
      content_type: "image/jpeg",
      source_key: "uploads/test_image.jpg"
    )

    expect(result[:statusCode]).to eq(200)
    expect(result[:contentType]).to eq("image/jpeg")
    expect(Base64.decode64(result[:body]).bytesize).to be > 0
  end

  it "transforms a HEIC image" do
    fixture = File.expand_path("fixtures/test_image.heic", __dir__)
    stub_s3_download(fixture)

    result = invoke(
      transformations: {
        "resize" => "100",
        "crop" => "100x50+0+0"
      },
      content_type: "image/heic",
      source_key: "uploads/test_image.heic"
    )

    expect(result[:statusCode]).to eq(200)
    expect(result[:contentType]).to eq("image/jpeg")
    expect(Base64.decode64(result[:body]).bytesize).to be > 0
  end

  it "accepts the format key Active Storage includes on variant transformations" do
    fixture = File.expand_path("fixtures/test_image.png", __dir__)
    stub_s3_download(fixture)

    result = invoke(
      transformations: {
        "format" => "png",
        "resize" => "100",
        "crop" => "100x50+0+0"
      }
    )

    expect(result[:statusCode]).to eq(200)
    expect(result[:contentType]).to eq("image/png")
    expect(Base64.decode64(result[:body]).bytesize).to be > 0
  end

  it "rejects unknown transformation keys" do
    fixture = File.expand_path("fixtures/test_image.png", __dir__)
    stub_s3_download(fixture)

    result = invoke(
      transformations: {
        "resize" => "100",
        "operation" => "strip"
      }
    )

    expect(result[:statusCode]).to eq(500)
    expect(result[:body]).to include("unsupported transformation")
  end

  it "rejects non-image content even when the payload claims an image type" do
    Tempfile.create(["not-an-image", ".png"]) do |file|
      file.write("this is not an image")
      file.flush
      stub_s3_download(file.path)

      result = invoke(
        transformations: {
          "resize" => "100",
          "crop" => "100x50+0+0"
        },
        content_type: "image/png",
        source_key: "uploads/not-an-image.png"
      )

      expect(result[:statusCode]).to eq(500)
      expect(result[:body]).to include("unsupported image type")
    end
  end
end
