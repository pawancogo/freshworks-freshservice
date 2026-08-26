# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::BusinessObjectImportCsvEncoding, type: :helper do
  let(:test_instance) { Object.new.extend(described_class) }
  let(:file_location) { 'import/1/business_object/1/file.csv' }
  let(:bucket) { S3_CONFIG[:bucket] }

  describe '#content_of' do
    it 'returns empty string when storage returns nil' do
      allow(CloudAdapter::Storage).to receive(:read).with(file_location, bucket).and_return(nil)
      expect(test_instance.content_of(file_location, bucket)).to eq('')
    end

    it 'returns empty string when storage returns empty bytes' do
      allow(CloudAdapter::Storage).to receive(:read).with(file_location, bucket).and_return('')
      expect(test_instance.content_of(file_location, bucket)).to eq('')
    end

    it 'preserves utf-8 accented characters' do
      csv = "Record Id,Job Titles FR\n1,Analyste, crédit et collection\n"
      allow(CloudAdapter::Storage).to receive(:read).with(file_location, bucket).and_return(csv)

      expect(test_instance.content_of(file_location, bucket)).to include('crédit')
    end

    it 'decodes windows-1252 (excel default csv) accented characters' do
      csv_utf8 = "Record Id,Title\n1,Vice-président\n"
      csv_cp1252 = csv_utf8.encode(Encoding::Windows_1252)
      allow(CloudAdapter::Storage).to receive(:read).with(file_location, bucket).and_return(csv_cp1252)

      decoded = test_instance.content_of(file_location, bucket)
      expect(decoded).to include('président')
      expect(decoded).to be_valid_encoding
    end

    it 'decodes when storage returns utf-8-labelled bytes that are not valid utf-8 (cp1252 excel export)' do
      # Mislabelled UTF-8 with CP1252 bytes — calling blank? on this would raise ArgumentError in some paths
      mislabelled = "Vice-président\n".encode(Encoding::Windows_1252).force_encoding(Encoding::UTF_8)
      allow(CloudAdapter::Storage).to receive(:read).with(file_location, bucket).and_return(mislabelled)

      decoded = test_instance.content_of(file_location, bucket)
      expect(decoded).to include('président')
      expect(decoded).to be_valid_encoding
    end
  end
end
