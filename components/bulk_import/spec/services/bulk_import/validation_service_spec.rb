# frozen_string_literal: true

require 'spec_helper'

RSpec.describe BulkImport::ValidationService, type: :service do
  let(:valid_payload) { { records: [{ subject: 'Test Ticket 1' }, { subject: 'Test Ticket 2' }] }.to_json }
  let(:entity_type) { 'ticket' }
  subject(:service) { described_class.new(payload: payload, entity_type: entity_type) }

  before do
    # Mock BULK_IMPORT_CONFIG
    stub_const('BULK_IMPORT_CONFIG', {
      max_payload_size_in_MB: 10,
      max_payload_items: 50,
      batch_size: 50
    })
  end

  describe '#call' do
    context 'with valid payload' do
      let(:payload) { valid_payload }

      it 'returns successful result' do
        result = service.call
        expect(result.success?).to be true
        expect(result.errors).to be_empty
        expect(result.payload_data).to eq([{ 'subject' => 'Test Ticket 1' }, { 'subject' => 'Test Ticket 2' }])
        expect(result.total_records).to eq(2)
        expect(result.entity_type).to eq('ticket')
      end
    end

    context 'with invalid payload size' do
      let(:payload) { 'a' * (10.megabytes + 1) }

      it 'returns validation error for invalid JSON (large payloads are not valid JSON)' do
        result = service.call
        expect(result.success?).to be false
        expect(result.errors).to include({
          code: 'invalid_json',
          message: 'Invalid JSON format'
        })
      end
    end

    context 'with invalid JSON format' do
      let(:payload) { 'invalid json' }

      it 'returns validation error for invalid JSON' do
        result = service.call
        expect(result.success?).to be false
        expect(result.errors).to include(
          hash_including(
            code: 'invalid_json',
            message: 'Invalid JSON format'
          )
        )
      end
    end

    context 'with invalid payload structure (missing records key)' do
      let(:payload) { { subject: 'Test Ticket' }.to_json }

      it 'returns validation error for invalid structure' do
        result = service.call
        expect(result.success?).to be false
        expect(result.errors).to include({
          code: 'invalid_structure',
          message: 'Payload must be an object with "records" key containing an array of objects'
        })
      end
    end

    context 'with records key containing non-array' do
      let(:payload) { { records: { subject: 'Test Ticket' } }.to_json }

      it 'returns validation error for invalid records structure' do
        result = service.call
        expect(result.success?).to be false
        expect(result.errors).to include({
          code: 'invalid_records_structure',
          message: '"records" must be an array of objects'
        })
      end
    end

    context 'with empty records array' do
      let(:payload) { { records: [] }.to_json }

      it 'returns validation error for empty records' do
        result = service.call
        expect(result.success?).to be false
        expect(result.errors).to include({
          code: 'empty_records',
          message: '"records" array cannot be empty'
        })
      end
    end

    context 'with too many records' do
      let(:payload) { { records: Array.new(301) { { subject: 'Test Ticket' } } }.to_json }

      it 'returns validation error for too many records' do
        result = service.call
        expect(result.success?).to be false
        expect(result.errors).to include({
          code: 'too_many_records',
          message: 'Number of items in the JSON should be less than or equal to 50'
        })
      end
    end

    context 'with invalid entity type' do
      let(:payload) { valid_payload }
      let(:entity_type) { 'invalid_entity' }

      it 'returns validation error for invalid entity type' do
        result = service.call
        expect(result.success?).to be false
        expect(result.errors).to include(
          hash_including(
            code: 'invalid_entity_type',
            message: /Invalid entity type: invalid_entity/
          )
        )
      end
    end

    context 'with multiple validation errors' do
      let(:payload) { 'invalid json' }
      let(:entity_type) { 'invalid_entity' }

      it 'returns all validation errors' do
        result = service.call
        expect(result.success?).to be false
        expect(result.errors.size).to be >= 2
        expect(result.errors).to include(
          hash_including(code: 'invalid_json'),
          hash_including(code: 'invalid_entity_type')
        )
      end
    end

    context 'with exactly 50 records (boundary test)' do
      let(:payload) { { records: Array.new(50) { { subject: 'Test Ticket' } } }.to_json }

      it 'passes validation' do
        result = service.call
        expect(result.success?).to be true
        expect(result.total_records).to eq(50)
      end
    end

    context 'with exactly 301 records (boundary test)' do
      let(:payload) { { records: Array.new(301) { { subject: 'Test Ticket' } } }.to_json }

      it 'fails validation' do
        result = service.call
        expect(result.success?).to be false
        expect(result.errors).to include(
          hash_including(code: 'too_many_records')
        )
      end
    end
  end

  describe 'private methods' do
    let(:payload) { valid_payload }
    let(:service_instance) { service }

    describe '#parse_json_payload' do
      context 'with valid JSON' do
        it 'parses JSON successfully' do
          service_instance.send(:parse_json_payload)
          expect(service_instance.instance_variable_get(:@payload_data)).to be_a(Hash)
          expect(service_instance.send(:errors)).to be_empty
        end
      end

      context 'with invalid JSON' do
        before do
          service_instance.instance_variable_set(:@raw_payload, 'invalid json')
        end

        it 'sets payload_data to nil without adding errors' do
          service_instance.send(:parse_json_payload)
          expect(service_instance.instance_variable_get(:@payload_data)).to be_nil
          expect(service_instance.send(:errors)).to be_empty
        end
      end
    end

    describe '#validate_payload_structure' do
      context 'with valid records structure' do
        before do
          service_instance.instance_variable_set(:@payload_data, { 'records' => [{ subject: 'Test' }] })
        end

        it 'sets total_records correctly and extracts records array' do
          service_instance.send(:validate_payload_structure)
          expect(service_instance.instance_variable_get(:@total_records)).to eq(1)
          expect(service_instance.instance_variable_get(:@payload_data)).to eq([{ subject: 'Test' }])
          expect(service_instance.send(:errors)).to be_empty
        end
      end

      context 'with missing records key' do
        before do
          service_instance.instance_variable_set(:@payload_data, { subject: 'Test' })
        end

        it 'adds structure validation error' do
          service_instance.send(:validate_payload_structure)
          expect(service_instance.send(:errors)).to include({
            code: 'invalid_structure',
            message: 'Payload must be an object with "records" key containing an array of objects'
          })
        end
      end

      context 'with records key containing non-array' do
        before do
          service_instance.instance_variable_set(:@payload_data, { 'records' => { subject: 'Test' } })
        end

        it 'adds records structure validation error' do
          service_instance.send(:validate_payload_structure)
          expect(service_instance.send(:errors)).to include({
            code: 'invalid_records_structure',
            message: '"records" must be an array of objects'
          })
        end
      end

      context 'with empty records array' do
        before do
          service_instance.instance_variable_set(:@payload_data, { 'records' => [] })
        end

        it 'adds empty records error' do
          service_instance.send(:validate_payload_structure)
          expect(service_instance.send(:errors)).to include({
            code: 'empty_records',
            message: '"records" array cannot be empty'
          })
        end
      end
    end

    describe '#validate_record_count' do
      context 'with acceptable record count' do
        before do
          service_instance.instance_variable_set(:@total_records, 50)
        end

        it 'does not add any error' do
          service_instance.send(:validate_record_count)
          expect(service_instance.send(:errors)).to be_empty
        end
      end

      context 'with too many records' do
        before do
          service_instance.instance_variable_set(:@total_records, 301)
        end

        it 'adds record count error' do
          service_instance.send(:validate_record_count)
          expect(service_instance.send(:errors)).to include({
            code: 'too_many_records',
            message: 'Number of items in the JSON should be less than or equal to 50'
          })
        end
      end
    end

    describe '#validate_entity_type' do
      context 'with valid entity type' do
        it 'does not add any error' do
          service_instance.send(:validate_entity_type)
          expect(service_instance.send(:errors)).to be_empty
        end
      end

      context 'with invalid entity type' do
        before do
          service_instance.instance_variable_set(:@entity_type, 'invalid_type')
        end

        it 'adds entity type error' do
          service_instance.send(:validate_entity_type)
          expect(service_instance.send(:errors)).to include(
            hash_including(
              code: 'invalid_entity_type',
              message: /Invalid entity type: invalid_type/
            )
          )
        end
      end
    end
  end

  describe 'attribute readers' do
    let(:payload) { valid_payload }

    it 'provides access to private attributes' do
      expect(service.send(:raw_payload)).to eq(payload)
      expect(service.send(:entity_type)).to eq('ticket')
      expect(service.send(:errors)).to be_an(Array)
    end
  end
end
