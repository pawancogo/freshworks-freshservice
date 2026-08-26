# frozen_string_literal: true

require 'spec_helper'

RSpec.describe CompressionUtil, type: :helper do
  describe '.compress_ids' do
    it 'compresses array of IDs to Base64-encoded GZIP string' do
      ids = [1, 2, 3, 100, 500]
      result = described_class.compress_ids(ids)

      expect(result).to be_a(String)
      # Verify it can be decompressed back
      decompressed = JSON.parse(Zlib::Inflate.inflate(Base64.strict_decode64(result)))
      expect(decompressed).to eq(ids)
    end

    it 'returns nil for empty array' do
      expect(described_class.compress_ids([])).to be_nil
    end

    it 'returns nil for nil input' do
      expect(described_class.compress_ids(nil)).to be_nil
    end

    it 'handles large arrays efficiently' do
      ids = (1..1000).to_a
      result = described_class.compress_ids(ids)

      expect(result).to be_a(String)
      # Compressed size should be smaller than raw JSON
      expect(result.length).to be < ids.to_json.length
    end
  end
end
