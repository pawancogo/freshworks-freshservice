# frozen_string_literal: true
require 'rails_helper'
require 'csv'

RSpec.describe Sharepoint::Export::CsvGenerator, type: :module do
  describe '#generate_csv' do
    subject { described_class.generate_csv(records: records) }
    let(:header) { "Document title,Failure reason\n" }

    context 'when records list is empty' do
      let(:records) { [] }
      it 'returns an empty string' do
        expect(subject).to eq('')
      end
    end
    context 'when records list contains data' do
      let(:records) do
        [
          { title: 'Doc A', reason: 'Permission Denied' },
          { title: 'Doc B', reason: 'File Not Found' }
        ]
      end
      let(:expected_csv) do
        header +
          "Doc A,Permission Denied\n" +
          "Doc B,File Not Found\n"
      end
      it 'generates CSV content with correct headers and data' do
        expect(subject).to eq(expected_csv)
      end
    end
  end

  describe '#filename' do
    it 'generates a filename with timestamp' do
      time = Time.zone.local(2025, 10, 21, 10, 30, 0)
      Timecop.freeze(time) do
        filename = Sharepoint::Export::CsvGenerator.filename
        expected_timestamp = '20251021_103000'
        expect(filename).to eq("sharepoint_sync_logs_#{expected_timestamp}.csv")
      end
    end
  end
end
