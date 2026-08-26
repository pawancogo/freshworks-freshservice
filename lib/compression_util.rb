# frozen_string_literal: true

module CompressionUtil
  # Compresses an array of IDs using GZIP and encodes as Base64
  # Returns nil if the array is empty or nil
  # Consumer should decode: Base64.decode -> Zlib.inflate -> JSON.parse
  def compress_ids(ids)
    return nil if ids.blank?

    compressed = Zlib::Deflate.deflate(ids.to_json, Zlib::BEST_COMPRESSION)
    Base64.strict_encode64(compressed)
  end

  module_function :compress_ids
end
