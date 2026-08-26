# frozen_string_literal: true

require 'spec_helper'

RSpec.describe LookupFields::BoLookupHelper, type: :unit do
  include Itil::BoLegoHelper

  context 'Business object lookup helper' do
    before(:each) do
      @test_instance = Object.new.extend(LookupFields::BoLookupHelper)
      @bo, @local_entity, @lego_entity_records = create_test_bo
      @bo_id = @bo.id
      allow(@test_instance).to receive(:load_bo).and_return(@local_entity)
      allow(@test_instance).to receive(:load_entity).and_return(@local_entity)
      allow(@test_instance).to receive(:fetch_multiple_lego_records).and_return(@lego_entity_records)
    end

    describe '#fetch_bo_display_ids_by_values' do
      it 'returns array of hashes with id and value when records are found' do
        field_options = { 'bo_id' => @bo_id }
        bo_lookup_value_array = [1, 2]
        lego_records_data = [
          dummy_entity_records_data(data: { 'bo_display_id' => 1, 'identity' => 'value1' }),
          dummy_entity_records_data(data: { 'bo_display_id' => 2, 'identity' => 'value2' })
        ]
        lego_records = LegoRecords.new(
          { records: lego_records_data },
          Lego::LegoRecord,
          @local_entity.id
        )
        allow(@test_instance).to receive(:fetch_multiple_lego_records).and_return(lego_records)

        result = @test_instance.safe_send(:fetch_bo_display_ids_by_values, field_options, bo_lookup_value_array)

        expect(result).to be_an(Array)
        expect(result.length).to eq(2)
        expect(result[0][:id]).to eq(1)
        expect(result[1][:id]).to eq(2)
      end

      it 'returns empty array when lego_entity is not found' do
        field_options = { 'bo_id' => @bo_id }
        bo_lookup_value_array = [1, 2]
        allow(@test_instance).to receive(:load_bo).and_return(nil)

        result = @test_instance.safe_send(:fetch_bo_display_ids_by_values, field_options, bo_lookup_value_array)

        expect(result).to eq([])
      end

      it 'handles batching when array size exceeds LEGO_MAX_PAGE_SIZE' do
        field_options = { 'bo_id' => @bo_id }
        large_array = (1..150).to_a
        lego_records_data_batch1 = (1..100).map do |id|
          dummy_entity_records_data(data: { 'bo_display_id' => id, 'identity' => "value#{id}" })
        end
        lego_records_data_batch2 = (101..150).map do |id|
          dummy_entity_records_data(data: { 'bo_display_id' => id, 'identity' => "value#{id}" })
        end
        lego_records_batch1 = LegoRecords.new(
          { records: lego_records_data_batch1 },
          Lego::LegoRecord,
          @local_entity.id
        )
        lego_records_batch2 = LegoRecords.new(
          { records: lego_records_data_batch2 },
          Lego::LegoRecord,
          @local_entity.id
        )
        allow(@test_instance).to receive(:fetch_multiple_lego_records).and_return(lego_records_batch1, lego_records_batch2)

        result = @test_instance.safe_send(:fetch_bo_display_ids_by_values, field_options, large_array)

        expect(result.length).to eq(150)
        expect(result.first[:id]).to eq(1)
        expect(result.last[:id]).to eq(150)
      end

      it 'returns empty array when bo_lookup_value_array is empty' do
        field_options = { 'bo_id' => @bo_id }

        result = @test_instance.safe_send(:fetch_bo_display_ids_by_values, field_options, [])

        expect(result).to eq([])
      end

      it 'returns empty array when no records are found' do
        field_options = { 'bo_id' => @bo_id }
        bo_lookup_value_array = [1, 2]
        empty_lego_records = LegoRecords.new(
          { records: [] },
          Lego::LegoRecord,
          @local_entity.id
        )
        allow(@test_instance).to receive(:fetch_multiple_lego_records).and_return(empty_lego_records)

        result = @test_instance.safe_send(:fetch_bo_display_ids_by_values, field_options, bo_lookup_value_array)

        expect(result).to eq([])
      end

      it 'skips non-LegoRecords responses' do
        field_options = { 'bo_id' => @bo_id }
        bo_lookup_value_array = [1, 2]
        allow(@test_instance).to receive(:fetch_multiple_lego_records).and_return(nil, 'invalid')

        result = @test_instance.safe_send(:fetch_bo_display_ids_by_values, field_options, bo_lookup_value_array)

        expect(result).to eq([])
      end

      it 'handles errors gracefully and returns empty array' do
        field_options = { 'bo_id' => @bo_id }
        bo_lookup_value_array = [1, 2]
        allow(@test_instance).to receive(:load_bo).and_raise(StandardError.new('Test error'))
        allow(Rails.logger).to receive(:info)

        result = @test_instance.safe_send(:fetch_bo_display_ids_by_values, field_options, bo_lookup_value_array)

        expect(result).to eq([])
        expect(Rails.logger).to have_received(:info).with(/LEGO Error/)
      end
    end
  end

  def create_test_bo
    local_ent_data = dummy_lego_entity_data(
      form_options: {
        'fs_identity_fields' => 'identity',
        'unique_attributes' => 'name'
      }
    )
    local_ent_data['fields'] = minimal_bo_entity_fields
    dummy_bo = persist_minimal_business_object(local_ent_data)
    local_entity = Lego::LegoEntity.new(local_ent_data)
    [dummy_bo, local_entity, sample_lego_records(local_entity)]
  end

  def minimal_bo_entity_fields
    [
      dummy_entity_field_data(name: 'identity', label: 'identity', type: 'TEXT', position: 2),
      dummy_entity_field_data(name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', position: 1)
    ]
  end

  def persist_minimal_business_object(local_ent_data)
    Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end
  end

  def sample_lego_records(local_entity)
    LegoRecords.new(
      { records: sample_record_payloads },
      Lego::LegoRecord,
      local_entity.id.to_i
    )
  end

  def sample_record_payloads
    [
      dummy_entity_records_data(data: { 'bo_display_id' => 1, 'identity' => 'identity_field_text' }),
      dummy_entity_records_data(data: { 'bo_display_id' => 2, 'identity' => 'identity_field_text_2' })
    ]
  end
end
