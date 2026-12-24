# frozen_string_literal: true

module ActiveStorage
  module VariationDigest
    def digest
      # JSON signed keys decode strings as UTF-8; Marshal.dump treats that as a
      # different value from the US-ASCII strings built in memory.
      normalized = ActiveSupport::JSON.decode(
        ActiveSupport::JSON.encode(transformations)
      ).deep_symbolize_keys
      OpenSSL::Digest::SHA1.base64digest(Marshal.dump(normalized))
    end
  end
end
