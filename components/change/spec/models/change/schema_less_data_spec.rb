# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Change::SchemaLessData, type: :model do
  describe '#parsed_score_details' do
    let(:record) { described_class.new }

    context 'when score_details is blank' do
      it 'returns nil when score_details is nil' do
        record.score_details = nil
        expect(record.parsed_score_details).to be_nil
      end

      it 'returns nil when score_details is empty string' do
        record.score_details = ''
        expect(record.parsed_score_details).to be_nil
      end
    end

    context 'when score_details is a JSON string' do
      it 'parses and returns the hash' do
        details = { 'sources' => { 'risk_profile' => { 'score' => 52.5 } } }
        record.score_details = details.to_json

        result = record.parsed_score_details

        expect(result).to be_a(Hash)
        expect(result.dig('sources', 'risk_profile', 'score')).to eq(52.5)
      end
    end

  end
end
