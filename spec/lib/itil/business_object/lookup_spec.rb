# frozen_string_literal: true
require 'spec_helper'

describe Itil::BusinessObject::Lookup do

  include Itil::BoLegoHelper
  let(:mock_executor_instance) { Object.new.extend(Itil::BusinessObject::Lookup) }

  context 'test lookups' do

    it 'should return correct assets' do
      expected_response = @account.config_items.first

      actual_response = mock_executor_instance.list_of_asset([expected_response.id])

      expect(actual_response.dig(expected_response.id, :value)).to eq(expected_response.name)
    end

    it 'should return correct requester' do
      expected_response = @account.users.first

      actual_response = mock_executor_instance.list_of_requester([expected_response.id])

      expect(actual_response.dig(expected_response.id, :value)).to eq(expected_response.name)
      expect(actual_response.dig(expected_response.id, :email)).to eq(expected_response.email)
    end

    it 'should return correct agents' do
      expected_response = @account.technicians.first

      actual_response = mock_executor_instance.list_of_agent([expected_response.id])

      expect(actual_response.dig(expected_response.id, :value)).to eq(expected_response.name)
      expect(actual_response.dig(expected_response.id, :email)).to eq(expected_response.email)
    end

    it 'should return correct departments' do
      expected_response = @account.departments.first

      actual_response = mock_executor_instance.list_of_department([expected_response.id])

      expect(actual_response.dig(expected_response.id, :value)).to eq(expected_response.name)
    end

    it 'should return correct service item' do
      expected_response = @account.catalog_items.first

      actual_response = mock_executor_instance.list_of_service_item([expected_response.id.to_s])

      expect(actual_response.dig(expected_response.id, :value)).to eq(expected_response.name)
    end

    it 'should return correct group' do
      expected_response = @account.groups.first

      actual_response = mock_executor_instance.list_of_group(expected_response.id)

      expect(actual_response.dig(expected_response.id, :value)).to eq(expected_response.name)
    end

    it 'should return correct cab' do
      expected_response = @account.cabs.first

      actual_response = mock_executor_instance.list_of_cab([expected_response.id])

      expect(actual_response.dig(expected_response.id, :value)).to eq(expected_response.name)
    end

    it 'should return correct location' do
      expected_response = @account.cmdb_locations.first

      actual_response = mock_executor_instance.list_of_location([expected_response.id])

      expect(actual_response.dig(expected_response.id, :value)).to eq(expected_response.name)
    end

    it 'should return nothing when id is invalid' do
      invalid_input_id = @account.config_items.select(:id).max.id + 1

      actual_response = mock_executor_instance.list_of_asset([invalid_input_id])

      expect(actual_response.empty?).to eq(true)
    end

    it 'should return nothing when id is invalid string' do
      actual_response = mock_executor_instance.list_of_asset(['aa'])

      expect(actual_response.empty?).to eq(true)
    end

    it 'should return nothing when id is nil' do
      actual_response = mock_executor_instance.list_of_asset(nil)

      expect(actual_response.empty?).to eq(true)
    end

    it 'should return records of child custom objects - lookup records' do
      # create test lookup object and record
      local_ent_data_lookup = dummy_lego_entity_data(form_options: {'fs_identity_fields' => 'lookup_name'})
      local_ent_data_lookup['fields'] = []
      local_ent_data_lookup['fields'].push(dummy_entity_field_data(name: 'lookup_name'))
      local_entity_lookup = Lego::LegoEntity.new(local_ent_data_lookup)
      local_records_lookup_data = []
      1.upto(200) do |_i|
        local_records_lookup_data << dummy_entity_records_data(data: {'lookup_name' => "record_field_name"})
      end
      local_records_lookup = LegoRecords.new(
        { records: local_records_lookup_data },
        Lego::LegoRecord,
        local_entity_lookup.id.to_i
      )
      # set new bussiness_object
      Account.current.business_objects.new.tap do |business_object|
        business_object.lego_entity_id = local_entity_lookup.id.to_i
        business_object.title = Faker::Lorem.characters(number: 10)
        business_object.id_field = true
        business_object.last_updated_user_id = Account.current.users.first.id
        business_object.save
      end
      # set the record_ids in sample lookup values
      business_object_lookup = {}
      bo_id = Account.current.business_objects.last.id
      business_object_lookup[:field_name] = {"lookup_name" => bo_id}
      business_object_lookup[:rec_ids] = { }
      business_object_lookup[:rec_ids][bo_id] = local_records_lookup.data.map(&:id)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity_lookup)
      allow(Lego::LegoRecord).to receive(:where).and_return(local_records_lookup)
      allow(Lego::LegoRecord).to receive(:count).and_return({count: 3})
      actual_response = mock_executor_instance.list_of_custom_object(business_object_lookup)
      expect(actual_response).not_to eq(nil)
    end
  end
end
