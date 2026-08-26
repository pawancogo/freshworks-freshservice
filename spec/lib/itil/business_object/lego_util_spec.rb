# frozen_string_literal: true
require 'spec_helper'

describe Itil::BusinessObject::LegoUtil do
  include Itil::BusinessObject::LegoUtil
  include Itil::BoLegoHelper

  before_all do
    @user = @agent
    Itil::BusinessObject.delete_all
    @business_object = create_business_object
  end

  def key_name
    'text_field'
  end

  def new_random_string(size)
    Faker::Lorem.characters(number: size)
  end

  def dummy_entity_id
    Faker::Number.number(digits: 6).to_i
  end

  def create_business_object(**overrides)
    Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = overrides[:lego_entity_id] || Faker::Number.number(digits: 6)
      business_object.title = overrides[:title] || Faker::Lorem.characters(number: 10)
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.workspace_id = overrides[:workspace_id] if overrides[:workspace_id]
      business_object.save
    end
  end

  def lego_entity_stub_value(form_options = {})
    catalog_item = @account.catalog_items.first
    catalog_field = catalog_item&.fs_visible_fields&.first
    contact_field = @account.contact_fields.first
    entity_field_data = [{name: 'bo_created_by', type: 'AUTO_COMPLETE', field_options: {"field_type": '1', "source_id": '1'}}, {name: 'bo_updated_by', type: 'AUTO_COMPLETE', field_options: {"field_type": '1', "source_id": '1'}}, {name: 'bo_created_at', type: 'DATE_TIME', field_options: {}}, {name: 'bo_updated_at', type: 'DATE_TIME', field_options: {}}, {name: 'bo_display_id', type: 'NUMBER', field_options: {}}, {name: 'item_id', type: 'NUMBER', field_options: {}}, {name: 'text_field', type: 'TEXT', field_options: {}}, {name: 'approver', type: 'AUTO_COMPLETE', field_options: {"field_type": 2, "source_id": 4, "field_id": contact_field&.id}}, {name: 'item_name', type: 'AUTO_COMPLETE', field_options: {"field_type": 2, "source_id": 5, "field_id": catalog_field&.id, "catalog_item_id": catalog_item&.id}}, {name: 'date', type: 'DATE', field_options: {}}, {name: 'date_time', type: 'DATE_TIME', field_options: {}}]
    local_ent_data = dummy_lego_entity_data(form_options: form_options)
    local_ent_data['fields'] = []

    entity_field_data.each do |entity_val|
      entity_val[:field_options].with_indifferent_access
      local_ent_data['fields'].push(dummy_entity_field_data(**entity_val))
    end

    Lego::LegoEntity.new(local_ent_data)
  end

  context 'load_record_by_identity_field_value method coverage' do
    let(:lego_entity) { double('LegoEntity', id: 123, form_options: { 'fs_identity_fields' => 'test_field' }) }
    let(:identity_field_value) { 'test_value' }

    before do
      allow(Lego::LegoRecord).to receive(:where).and_return(double('records', data: [double('record')]))
    end

    it 'covers load_record_by_identity_field_value with valid parameters' do
      expect(Lego::LegoRecord).to receive(:where).with(lego_entity.id, { 'test_field' => 'test_value' })
      result = load_record_by_identity_field_value(lego_entity, identity_field_value)
      expect(result).to be_present
    end

    it 'covers load_record_by_identity_field_value with nil lego_entity' do
      result = load_record_by_identity_field_value(nil, identity_field_value)
      expect(result).to be_falsey
    end

    it 'covers load_record_by_identity_field_value with nil identity_field_value' do
      result = load_record_by_identity_field_value(lego_entity, nil)
      expect(result).to be_falsey
    end
  end

  # rubocop:disable Layout/AlignParameters
  def lego_record_stub_value
    local_records_data = [dummy_entity_records_data(data: {'bo_created_by': '1', 'bo_display_id': 2, 'bo_updated_by': '1', 'bo_created_at': '2021-02-18T21:02:46.510Z', 'item_id': 1, 'text_field': 'text', 'date': '2021-04-17', 'date_time': '2021-04-17T00:00:00Z'})]
    LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      lego_entity_stub_value.id.to_i
    )
  end
  # rubocop:enable Layout/AlignParameters

  context 'test LegoUtil module entity methods' do

    it 'test update lego entity when input is valid' do
      lego_entity_mock = lego_entity_stub_value
      allow(lego_entity_mock).to receive(:save).and_return(true)
      allow(Lego::LegoEntity).to receive(:find).and_return(lego_entity_mock)
      receive(:load_entity).and_return(lego_entity_mock)
      entity_params = {title: new_random_string(20)}

      lego_response = update_lego_entity(dummy_entity_id, entity_params)

      expect(lego_response.title).to eq(entity_params[:title])
    end

    it 'test update lego entity when input is invalid' do
      receive(:load_entity).and_return(lego_entity_stub_value)
      entity_params = {title: new_random_string(20)}

      lego_response = update_lego_entity(nil, entity_params)

      expect(lego_response).to eq(false)
    end

    it 'test delete lego entity when input is valid' do
      allow(Lego::LegoEntity).to receive(:delete).and_return(true)
      receive(:remove_record_display_id).and_return(true)

      lego_response = delete_lego_entity(1234)

      expect(lego_response).to eq(false)
    end
  end

  context 'test LegoUtil module lego record methods' do

    it 'test add lego record method when input is valid' do
      allow(Lego::LegoEntity).to receive(:find).and_return(lego_entity_stub_value)
      allow_any_instance_of(Lego::LegoRecord).to receive(:save).and_return(true)
      record_params = {key_name => new_random_string(5)}

      lego_response = add_lego_record(dummy_entity_id, record_params)

      expect(lego_response.class).to eq(Lego::LegoRecord)
      expect(lego_response.data[key_name.to_sym]).to eq(record_params[key_name.to_sym])
    end

    it 'test add lego record method when input is invalid' do
      allow(Lego::LegoEntity).to receive(:find).and_return(lego_entity_stub_value)
      allow_any_instance_of(Lego::LegoRecord).to receive(:save).and_return(false)
      record_params = nil

      lego_response = add_lego_record(dummy_entity_id, record_params)

      expect(lego_response).to eq(false)
    end

    it 'test update lego record method when input is valid' do
      allow(Lego::LegoEntity).to receive(:find).and_return(lego_entity_stub_value({'fs_identity_fields' => 'text_field'}))
      allow_any_instance_of(Lego::LegoRecord).to receive(:save).and_return(true)
      receive(:load_entity).and_return(lego_entity_stub_value({'fs_identity_fields' => 'text_field'}))
      update_params = {
          data: {
              "bo_created_at": '2021-12-04',
              "bo_created_by": Faker::Lorem.characters(number: 20),
              "bo_display_id": 1,
              "text_field": Faker::Lorem.characters(number: 20),
          },
        id: 1
      }
      lego_record = Lego::LegoRecord.new({entity_id: dummy_entity_id, data: update_params[:data]})
      allow(Lego::LegoRecord).to receive(:find).and_return(lego_record)
      receive(:load_record).and_return(lego_record)
      update_params[:data].merge!({key_name => Faker::Lorem.characters(number: 20)})
      allow(Account.current.business_objects).to receive(:find_by).and_return(Account.current.business_objects.first)
      lego_response = update_lego_record(dummy_entity_id, 1, update_params)

      expect(lego_response.class).to eq(Lego::LegoRecord)
      expect(lego_response.data[key_name.to_sym]).to eq(update_params[key_name.to_sym])
    end

    it 'test update lego record method to update tickets es when change in identity field' do
      allow(Lego::LegoEntity).to receive(:find).and_return(lego_entity_stub_value({'fs_identity_fields' => 'text_field'}))
      allow_any_instance_of(Lego::LegoRecord).to receive(:save).and_return(true)
      receive(:load_entity).and_return(lego_entity_stub_value({'fs_identity_fields' => 'text_field'}))
      update_params = {
          data: {
              "bo_created_at": '2021-12-04',
              "bo_created_by": Faker::Lorem.characters(number: 20),
              "bo_display_id": 1,
              "text_field": Faker::Lorem.characters(number: 20),
          },
        id: 1
      }
      lego_record = Lego::LegoRecord.new({entity_id: dummy_entity_id, data: update_params[:data]})
      allow(Lego::LegoRecord).to receive(:find).and_return(lego_record)
      receive(:load_record).and_return(lego_record)
      update_params[:data].merge!({key_name => Faker::Lorem.characters(number: 20)})
      dummy_bo = create_business_object
      allow_any_instance_of(Itil::BusinessObject.const_get(:ActiveRecord_Associations_CollectionProxy)).to receive(:find_by).and_return(dummy_bo)

      lego_response = update_lego_record(dummy_entity_id, 1, update_params)

      expect(lego_response.class).to eq(Lego::LegoRecord)
      expect(lego_response.data[key_name.to_sym]).to eq(update_params[key_name.to_sym])
    end

    it 'test update lego record method to update tickets es when change in identity field with lookup fields present' do
      allow(Lego::LegoEntity).to receive(:find).and_return(lego_entity_stub_value({'fs_identity_fields' => 'text_field'}))
      allow_any_instance_of(Lego::LegoRecord).to receive(:save).and_return(true)
      receive(:load_entity).and_return(lego_entity_stub_value({'fs_identity_fields' => 'text_field'}))
      update_params = {
          data: {
              "bo_created_at": '2021-12-04',
              "bo_created_by": Faker::Lorem.characters(number: 20),
              "bo_display_id": 1,
              "text_field": Faker::Lorem.characters(number: 20),
          },
        id: 1
      }
      lego_record = Lego::LegoRecord.new({entity_id: dummy_entity_id, data: update_params[:data]})
      allow(Lego::LegoRecord).to receive(:find).and_return(lego_record)
      receive(:load_record).and_return(lego_record)
      update_params[:data].merge!({key_name => Faker::Lorem.characters(number: 20)})
      dummy_bo = create_business_object
      allow_any_instance_of(Itil::BusinessObject.const_get(:ActiveRecord_Associations_CollectionProxy)).to receive(:find_by).and_return(dummy_bo)
      allow(Ticket::Search::WriteHelper).to receive(:fetch_ticket_lookup_conditions).and_return("test")
      lego_response = update_lego_record(dummy_entity_id, 1, update_params)

      expect(lego_response.class).to eq(Lego::LegoRecord)
      expect(lego_response.data[key_name.to_sym]).to eq(update_params[key_name.to_sym])
    end

    it 'test delete lego record method when input is valid' do
      allow(Lego::LegoRecord).to receive(:delete).and_return(true)

      lego_response = delete_lego_records(dummy_entity_id, [Faker::Number.number(digits: 3).to_i])

      expect(lego_response).to eq(true)
    end
  end

  context 'test LegoUtil module for helper methods' do

    it 'test load entity when id is valid' do
      allow(Lego::LegoEntity).to receive(:find).and_return(lego_entity_stub_value)

      lego_response = load_entity(dummy_entity_id)

      expect(lego_response.class).to eq(Lego::LegoEntity)
    end

    it 'test load entity when id is invalid' do
      allow(Lego::LegoEntity).to receive(:find).and_return(false)

      lego_response = load_entity(-1)

      expect(lego_response).to eq(false)
    end

    it 'test load bo when input is valid' do
      allow(Lego::LegoEntity).to receive(:find).and_return(lego_entity_stub_value)
      receive(:load_entity).and_return(lego_entity_stub_value)
      dummy_bo = create_business_object
      allow_any_instance_of(Itil::BusinessObject.const_get(:ActiveRecord_Associations_CollectionProxy)).to receive(:find_by).and_return(dummy_bo)
      lego_response = load_bo(dummy_bo.id)

      expect(lego_response.class).to eq(Lego::LegoEntity)

      dummy_bo.delete
    end

    it 'test load record when input is valid' do
      allow(Lego::LegoRecord).to receive(:find).and_return(lego_record_stub_value)

      lego_response = load_record(1, dummy_entity_id)

      expect(lego_response.class).to eq(LegoRecords)
    end

    it 'test load record when input is invalid' do
      allow(Lego::LegoRecord).to receive(:find).and_return(false)

      lego_response = load_record(nil, nil)

      expect(lego_response).to eq(false)
    end

    it 'test load record by display id when input is valid' do
      allow(Lego::LegoRecord).to receive(:where).and_return(lego_record_stub_value)

      lego_response = load_record_by_display_id(dummy_entity_id, 1)

      expect(lego_response.class).to eq(Lego::LegoRecord)
    end

    it 'test load record by display id when input is not valid' do
      allow(Lego::LegoRecord).to receive(:where).and_return(nil)

      lego_response = load_record_by_display_id(dummy_entity_id, -1)

      expect(lego_response).to eq(nil)
    end

    it 'test fetch lego records count' do
      count = 3
      allow(Lego::LegoRecord).to receive(:count).and_return({count: count})

      actual_count = fetch_lego_records_count(dummy_entity_id)

      expect(count).to eq(actual_count.to_i)
    end

    it 'test fetch lego analytics module name' do
      allow(Lego::LegoEntity).to receive(:find).and_return(lego_entity_stub_value)
      receive(:load_entity).and_return(lego_entity_stub_value)
      dummy_bo = create_business_object
      allow_any_instance_of(Itil::BusinessObject.const_get(:ActiveRecord_Associations_CollectionProxy)).to receive(:find_by).and_return(dummy_bo)
      url_response = instance_double(RestClient::Response,
        body: {
          "analytics_module_name" => nil
        }.to_json)
      allow(RestClient).to receive(:get).and_return(url_response)
      response = get_bo_analytics_module_name(dummy_bo.id)
      expect(response).to eq(nil)
    end

    it 'test delete record by display id when input is valid' do
      allow(Lego::LegoRecord).to receive(:where).and_return(lego_record_stub_value)
      allow_any_instance_of(Lego::LegoRecord).to receive(:delete).and_return(false)

      lego_response = delete_record_by_display_id(dummy_entity_id, 1)

      expect(lego_response).to eq(false)
    end

    it 'test source name method when input is valid' do
      source_id = Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:requester]
      field_type = Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:drop_down]

      source_name = source_name(source_id, field_type)

      expect(source_name).to eq(Itil::BusinessObject::BoConstants::DD_SOURCE_NAME_BY_ID[source_id].to_s)
    end

    it 'test list asset fields' do
      lego_response = list_asset_fields

      expect(lego_response.class).to eq(Array)
      expect(lego_response[0][:id]).to eq('id')
    end

    it 'test list asset fields without id_only_search parameter' do
      lego_response = list_asset_fields(false)

      expect(lego_response.class).to eq(Array)
      expect(lego_response.length).to be > 1
    end
  end

  context 'test Lego Util for date and date time fields' do

    it 'test add lego record method when date and date time is valid' do
      allow(Lego::LegoEntity).to receive(:find).and_return(lego_entity_stub_value)
      allow_any_instance_of(Lego::LegoRecord).to receive(:save).and_return(true)

      record_params = {
        'date': '2021-04-17',
        'date_time': '2021-04-17T00:00:00Z'
      }

      lego_response = add_lego_record(dummy_entity_id, record_params)

      expect(lego_response.class).to eq(Lego::LegoRecord)
      expect(lego_response.data[:date]).to eq(record_params[:date])
      expect(lego_response.data[:date_time]).to eq(record_params[:date_time])
    end

    it 'test add lego record method when date and date time is invalid' do
      allow(Lego::LegoEntity).to receive(:find).and_return(lego_entity_stub_value)
      allow_any_instance_of(Lego::LegoRecord).to receive(:save).and_return(false)
      record_params = {
        'date': '2021-44-17',
        'date_time': '2021-44-17T00:00:00Z'
      }

      lego_response = add_lego_record(dummy_entity_id, record_params)

      expect(lego_response.class).to eq(Hash)
    end
  end

  describe '#load_records_by_lego_display_id retry mechanism' do
    let(:entity_id) { 123 }
    let(:display_ids) { %w[ID001 ID002] }
    let(:display_fields) { %w[field1 field2] }
    let(:mock_records) { double('records', data: []) }

    before do
      RequestStore.store[:retry_lego_calls] = true
    end

    it 'should retry exactly 4 times when Lego service fails' do
      call_count = 0
      # Mock Lego::LegoRecord.bulk to always fail
      allow(Lego::LegoRecord).to receive(:bulk) do
        call_count += 1
        raise Lego::Errors::ServiceUnavailableOrDownError.new('Service down')
      end

      # Let the actual retry mechanism handle the retries
      expect { load_records_by_lego_display_id(entity_id, display_ids, display_fields) }
        .to raise_error(Lego::Errors::ServiceUnavailableOrDownError)

      # Verify it was called 4 times (max_tries = 4)
      expect(call_count).to eq(4)
    end

    it 'should handle Lego service failures through retry mechanism' do
      # Mock Lego service to always fail
      allow(Lego::LegoRecord).to receive(:bulk)
                                   .and_raise(Lego::Errors::ServiceUnavailableOrDownError.new('Service down'))

      # Let the actual retry mechanism handle the failures
      expect { load_records_by_lego_display_id(entity_id, display_ids, display_fields) }
        .to raise_error(Lego::Errors::ServiceUnavailableOrDownError)
    end

    it 'should return result when retry mechanism succeeds' do
      expected_result = mock_records

      # Mock Lego service to succeed
      allow(Lego::LegoRecord).to receive(:bulk)
                                   .with(entity_id, { display_ids: display_ids, display_fields: display_fields })
                                   .and_return(expected_result)

      result = load_records_by_lego_display_id(entity_id, display_ids, display_fields)

      expect(result).to eq(expected_result)
    end

    it 'should use newrelic_begin_rescue when retry is disabled' do
      RequestStore.store[:retry_lego_calls] = false
      expected_result = mock_records

      # Mock Lego service to succeed
      allow(Lego::LegoRecord).to receive(:bulk)
                                   .with(entity_id, { display_ids: display_ids, display_fields: display_fields })
                                   .and_return(expected_result)

      result = load_records_by_lego_display_id(entity_id, display_ids, display_fields)

      expect(result).to eq(expected_result)
    end

    it 'should return nil when retry is disabled and exception occurs' do
      RequestStore.store[:retry_lego_calls] = false

      # Mock Lego service to fail
      allow(Lego::LegoRecord).to receive(:bulk)
                                   .and_raise(StandardError.new('Some error'))

      result = load_records_by_lego_display_id(entity_id, display_ids, display_fields)

      expect(result).to eq(nil)
    end
  end

  describe '#load_records_by_lego_display_id retry mechanism' do
    let(:entity_id) { 123 }
    let(:display_ids) { %w[ID001 ID002] }
    let(:display_fields) { %w[field1 field2] }
    let(:mock_records) { double('records', data: []) }

    before do
      RequestStore.store[:retry_lego_calls] = true
    end

    context 'when retry mechanism is enabled' do
      it 'should retry exactly 4 times when Lego service fails' do
        call_count = 0
        # Mock Lego::LegoRecord.bulk to always fail
        allow(Lego::LegoRecord).to receive(:bulk) do
          call_count += 1
          raise Lego::Errors::ServiceUnavailableOrDownError.new('Service down')
        end

        # Verify RequestStore is set correctly
        expect(RequestStore.store[:retry_lego_calls]).to be true

        # Let the actual retry mechanism handle the retries
        expect { load_records_by_lego_display_id(entity_id, display_ids, display_fields) }
          .to raise_error(Lego::Errors::ServiceUnavailableOrDownError)

        # Verify it was called 4 times (max_tries = 4)
        expect(call_count).to eq(4)
      end

      it 'should handle Lego service failures through retry mechanism' do
        # Verify RequestStore is set correctly
        expect(RequestStore.store[:retry_lego_calls]).to be true
        # Mock Lego service to always fail
        allow(Lego::LegoRecord).to receive(:bulk)
          .and_raise(Lego::Errors::ServiceUnavailableOrDownError.new('Service down'))

        # Let the actual retry mechanism handle the failures
        expect { load_records_by_lego_display_id(entity_id, display_ids, display_fields) }
          .to raise_error(Lego::Errors::ServiceUnavailableOrDownError)
      end
    end
  end

  describe '#fetch_multiple_lego_records' do
    let(:lego_entity_id) { 123 }
    let(:record_display_ids) { [1, 2, 3] }
    let(:filter) { { bo_display_id: record_display_ids } }
    let(:mock_records) { double('LegoRecords', data: []) }

    before do
      allow(Lego::LegoRecord).to receive(:where).and_return(mock_records)
    end

    it 'calls Lego::LegoRecord.where without page_size when page_size is not provided' do
      fetch_multiple_lego_records(lego_entity_id, record_display_ids)

      expect(Lego::LegoRecord).to have_received(:where).with(lego_entity_id, filter, {})
    end

    it 'calls Lego::LegoRecord.where with page_size when page_size is provided' do
      page_size = 100
      fetch_multiple_lego_records(lego_entity_id, record_display_ids, page_size: page_size)

      expect(Lego::LegoRecord).to have_received(:where).with(lego_entity_id, filter, { page_size: page_size })
    end

    it 'does not include page_size in optional_params when page_size is nil' do
      fetch_multiple_lego_records(lego_entity_id, record_display_ids, page_size: nil)

      expect(Lego::LegoRecord).to have_received(:where).with(lego_entity_id, filter, {})
    end

    it 'does not include page_size in optional_params when page_size is empty string' do
      fetch_multiple_lego_records(lego_entity_id, record_display_ids, page_size: '')

      expect(Lego::LegoRecord).to have_received(:where).with(lego_entity_id, filter, {})
    end

    it 'does not include page_size in optional_params when page_size is 0' do
      fetch_multiple_lego_records(lego_entity_id, record_display_ids, page_size: 0)

      expect(Lego::LegoRecord).to have_received(:where).with(lego_entity_id, filter, {})
    end

    it 'returns the result from Lego::LegoRecord.where' do
      result = fetch_multiple_lego_records(lego_entity_id, record_display_ids)

      expect(result).to eq(mock_records)
    end

    it 'handles errors through newrelic_begin_rescue' do
      allow(Lego::LegoRecord).to receive(:where).and_raise(StandardError.new('Test error'))
      allow(self).to receive(:newrelic_begin_rescue).and_yield

      expect { fetch_multiple_lego_records(lego_entity_id, record_display_ids) }.to raise_error(StandardError)
    end
  end
end
