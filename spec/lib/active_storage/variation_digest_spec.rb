# frozen_string_literal: true

require "rails_helper"

RSpec.describe ActiveStorage::Variation do
  let(:blob) do
    ActiveStorage::Blob.create_and_upload!(
      io: file_fixture("test_image.png").open,
      filename: "test_image.png",
      content_type: "image/png"
    )
  end

  let(:variant) do
    blob.variant(resize: 1900.to_s, crop: "1900x500+0+0")
  end

  it "keeps the same digest after the signed variation key is decoded" do
    expect(described_class.decode(variant.variation.key).digest).to eq(variant.variation.digest)
  end

  it "does not treat a record stored under the pre-JSON Marshal digest as the current variant" do
    marshal_digest = OpenSSL::Digest::SHA1.base64digest(
      Marshal.dump(variant.variation.transformations)
    )
    blob.variant_records.create!(variation_digest: marshal_digest)

    expect(marshal_digest).not_to eq(variant.variation.digest)
    expect(blob.variant_records.exists?(variation_digest: variant.variation.digest)).to be(false)
  end
end
