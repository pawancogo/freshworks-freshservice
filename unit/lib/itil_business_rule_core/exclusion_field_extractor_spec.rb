# frozen_string_literal: true

require "#{ROOT}/lib/itil_business_rule_core/exclusion_field_extractor"

RSpec.describe ItilBusinessRuleCore::ExclusionFieldExtractor, type: :unit do
  before do
    jwt_stub = class_double('JWT', decode: [{}])
    stub_const('JWT', jwt_stub)
  end

  describe '.extract' do
    context 'when token is blank' do
      it 'returns empty array for nil token' do
        expect(described_class.extract(nil)).to eq([])
      end

      it 'returns empty array for empty string token' do
        expect(described_class.extract('')).to eq([])
      end

      it 'returns empty array for whitespace-only token' do
        expect(described_class.extract('   ')).to eq([])
      end
    end

    context 'when JWT decode fails' do
      it 'returns empty array when JWT.decode raises an error' do
        allow(JWT).to receive(:decode).and_raise(StandardError, 'Invalid token')
        expect(described_class.extract('invalid_token')).to eq([])
      end

      it 'returns empty array when JWT.decode returns nil' do
        allow(JWT).to receive(:decode).and_return([nil])
        expect(described_class.extract('token')).to eq([])
      end
    end

    context 'when exclude_field_hash is blank' do
      it 'returns empty array when decoded hash is empty' do
        allow(JWT).to receive(:decode).and_return([{}])
        expect(described_class.extract('token')).to eq([])
      end

      it 'returns empty array when decoded hash is nil' do
        allow(JWT).to receive(:decode).and_return([nil])
        expect(described_class.extract('token')).to eq([])
      end
    end

    context 'when token is valid' do
      it 'extracts and parses single field from token' do
        decoded_hash = { 'hidden' => '["field1", "field2"]' }
        allow(JWT).to receive(:decode).and_return([decoded_hash])

        result = described_class.extract('valid_token')
        expect(result).to eq(%w[field1 field2])
      end

      it 'extracts and parses multiple fields from token' do
        decoded_hash = {
          'hidden' => '["field1", "field2"]',
          'disabled' => '["field3"]',
          'optional' => '["field4", "field5"]'
        }
        allow(JWT).to receive(:decode).and_return([decoded_hash])

        result = described_class.extract('valid_token')
        expect(result).to eq(%w[field1 field2 field3 field4 field5])
      end

      it 'handles empty arrays in field values' do
        decoded_hash = {
          'hidden' => '[]',
          'disabled' => '["field1"]'
        }
        allow(JWT).to receive(:decode).and_return([decoded_hash])

        result = described_class.extract('valid_token')
        expect(result).to eq(['field1'])
      end

      it 'flattens nested arrays correctly' do
        decoded_hash = {
          'hidden' => '["field1", "field2"]',
          'disabled' => '["field3", "field4"]'
        }
        allow(JWT).to receive(:decode).and_return([decoded_hash])

        result = described_class.extract('valid_token')
        expect(result).to be_an(Array)
        expect(result.length).to eq(4)
        expect(result).to include('field1', 'field2', 'field3', 'field4')
      end
    end

    context 'when JSON parsing fails for a field value' do
      it 'returns empty array for that field and continues with others' do
        decoded_hash = {
          'hidden' => 'invalid_json',
          'disabled' => '["field1", "field2"]'
        }
        allow(JWT).to receive(:decode).and_return([decoded_hash])
        allow(JSON).to receive(:parse).with('invalid_json').and_raise(JSON::ParserError)
        allow(JSON).to receive(:parse).with('["field1", "field2"]').and_return(%w[field1 field2])

        result = described_class.extract('valid_token')
        expect(result).to eq(%w[field1 field2])
      end

      it 'handles multiple invalid JSON values' do
        decoded_hash = {
          'hidden' => 'invalid_json1',
          'disabled' => 'invalid_json2',
          'optional' => '["field1"]'
        }
        allow(JWT).to receive(:decode).and_return([decoded_hash])
        allow(JSON).to receive(:parse).with('invalid_json1').and_raise(JSON::ParserError)
        allow(JSON).to receive(:parse).with('invalid_json2').and_raise(JSON::ParserError)
        allow(JSON).to receive(:parse).with('["field1"]').and_return(['field1'])

        result = described_class.extract('valid_token')
        expect(result).to eq(['field1'])
      end
    end

    context 'edge cases' do
      it 'handles token with only invalid JSON values' do
        decoded_hash = {
          'hidden' => 'invalid_json1',
          'disabled' => 'invalid_json2'
        }
        allow(JWT).to receive(:decode).and_return([decoded_hash])
        allow(JSON).to receive(:parse).and_raise(JSON::ParserError)

        result = described_class.extract('valid_token')
        expect(result).to eq([])
      end

      it 'handles token with numeric values' do
        decoded_hash = {
          'hidden' => '[1, 2, 3]'
        }
        allow(JWT).to receive(:decode).and_return([decoded_hash])

        result = described_class.extract('valid_token')
        expect(result).to eq([1, 2, 3])
      end

      it 'handles token with mixed value types' do
        decoded_hash = {
          'hidden' => '["string1", 123, true]'
        }
        allow(JWT).to receive(:decode).and_return([decoded_hash])

        result = described_class.extract('valid_token')
        expect(result).to eq(['string1', 123, true])
      end

      it 'calls JWT.decode with correct parameters' do
        token = 'test_token'
        allow(JWT).to receive(:decode).and_return([{}])

        described_class.extract(token)

        expect(JWT).to have_received(:decode).with(token, '', false, { algorithm: 'HS256' })
      end
    end
  end
end
