# frozen_string_literal: true

require 'spec_helper'
require 'sidekiq/testing'
require_relative '../offboarding_helper'

RSpec.describe SupportOffboardingControllerMethods do
  include OffboardingHelper

  setup :activate_authlogic

  before do
    @account = @account.make_current
  end

  before_all do
    ActsAsTenant.current_tenant = @account
    @test_object = Object.new.extend(SupportOffboardingControllerMethods)
    @user = Account.current.users.find_by(id: 1).make_current
    enable_offboarding_feature_and_flags
    build_form
    build_asset_form
    build_software_form

    delete_all_actors_with_forms
    create_v2_fields_and_actors
    create_offboarding_lookup_field
    form = @account.employee_offboarding_form.actor_form
    form_data = construct_form_data(form.fields)
    create_offboarding_request(form_data.to_json)
  end

  context '#construct_lookup_field_data' do
    it '#construct_lookup_field_data should handle CO lookup field' do
      field_data = { id: '453bf7e6-1dc5-43de-b847-c4401f93d91a', name: 'cf_dummy_1', text: 'dummy', type: 501, label: 'dummy', value: '1', datasource: 'bo_48' }
      allow(@test_object).to receive(:bo_value).and_return('dummy_co_value')
      item_data = {}
      item_data[1] = {}
      transient_item_values = {}
      @test_object.instance_variable_set(:@item_data, item_data)
      @test_object.instance_variable_set(:@transient_item_values, transient_item_values)

      @test_object.safe_send(:construct_lookup_field_data, field_data, 1)
      expect(item_data.dig(1, 'cf_dummy_1', :name)).to eq('dummy_co_value')
      expect(transient_item_values.dig('cf_dummy_1')).to(eq('1'))

      allow(@test_object).to receive(:get_item_lookup_field_resolved_value)
      @test_object.safe_send(:construct_lookup_field_data, field_data, 1)
      expect(item_data.dig(1, 'cf_dummy_1', :name)).to(be_nil)
      expect(transient_item_values.dig('cf_dummy_1')).to(eq(''))

      @test_object.remove_instance_variable(:@item_data)
      @test_object.remove_instance_variable(:@transient_item_values)
    end

    it '#construct_lookup_field_data should handle CO lookup multiselect field' do
      field_data = { id: '453bf7e6-1dc5-43de-b847-c4401f93d91a', name: 'cf_dummy_1', text: 'dummy', type: 502, label: 'dummy', value: '1', datasource: 'bo_48' }
      allow(@test_object).to receive(:bo_source_values).and_return([[1, 'dummy_co_value']])
      item_data = {}
      item_data[1] = {}
      transient_item_values = {}
      @test_object.instance_variable_set(:@item_data, item_data)
      @test_object.instance_variable_set(:@transient_item_values, transient_item_values)

      @test_object.safe_send(:construct_lookup_field_data, field_data, 1)
      expect(item_data.dig(1, 'cf_dummy_1').class).to eq(Array)
      expect(item_data.dig(1, 'cf_dummy_1').first[:name]).to eq('dummy_co_value')
      expect(transient_item_values.dig('cf_dummy_1')).to(eq('1'))

      field_data = { id: '453bf7e6-1dc5-43de-b847-c4401f93d91a', name: 'cf_dummy_1', text: 'dummy', type: 502, label: 'dummy', value: nil, datasource: 'bo_48' }
      @test_object.safe_send(:construct_lookup_field_data, field_data, 1)
      expect(item_data.dig(1, 'cf_dummy_1')).to eq([])
      expect(transient_item_values.dig('cf_dummy_1')).to(eq(''))

      @test_object.remove_instance_variable(:@item_data)
      @test_object.remove_instance_variable(:@transient_item_values)
    end
  end

  it 'should test sanitize field' do
    field_data = { value: ['1'] }.deep_stringify_keys
    @test_object.safe_send(:sanitize_field, field_data)
    expect(field_data['value']).to eq(['1'])
  end

  context '#handle_field_data_custom_lookup' do
    it '#handle_field_data_custom_lookup should handle bo lookup' do
      field_data = {
        id: '096f360f-a257-4bdb-b261-607e2211c53d',
        value: '2,3',
        datasource: 'bo_48'
      }
      @test_object.instance_variable_set(:@field_data, {})
      response = @test_object.safe_send(:handle_field_data_custom_lookup, '096f360f-a257-4bdb-b261-607e2211c53d', field_data, {}, {})
      expect(response).to(eq([2, 3]))
    end

    it '#handle_field_data_custom_lookup when field value is empty' do
      field_data = {
        id: '096f360f-a257-4bdb-b261-607e2211c53d',
        datasource: 'bo_48'
      }
      @test_object.instance_variable_set(:@field_data, {})
      response = @test_object.safe_send(:handle_field_data_custom_lookup, '096f360f-a257-4bdb-b261-607e2211c53d', field_data, {}, {})
      expect(response).to(eq(0))
    end

    it '#handle_field_data_custom_lookup when parse_field_value returns nil' do
      field_data = {
        id: '096f360f-a257-4bdb-b261-607e2211c53d',
        datasource: 'bo_48'
      }
      allow(@test_object).to receive(:parse_field_value).and_return([])
      @test_object.instance_variable_set(:@field_data, {})
      response = @test_object.safe_send(:handle_field_data_custom_lookup, '096f360f-a257-4bdb-b261-607e2211c53d', field_data, {}, {})
      expect(response).to(be_nil)
    end

    it '#parse_field_value' do
      response = @test_object.safe_send(:parse_field_value, nil)
      expect(response).to(be_nil)
    end
  end

  context '#get_flattened_fields' do
    it 'get_flattend_fields should test dynamic field options' do
      fields = [
          {
          id: '096f360f-a257-4bdb-b261-607e2211c53d',
          value: '2,3',
          datasource: 'bo_48',
          options: 'dynamic',
          options_meta: [{}]
        }.deep_stringify_keys
      ]
      response = @test_object.safe_send(:get_flattend_fields, fields)
      expect(response[1]).to(eq({}))
    end
  end

  context '#visible_fields' do
    it 'visible_fields should test initiator' do
      allow_any_instance_of(Support::OffboardingRequestBuilderHelper).to receive(:offboarding_asset_form).and_return(@account.offboarding_asset_form)
      @test_object.instance_variable_set(:@asset_form_actor, 2)
      response = @test_object.safe_send(:visible_fields)
      expect(response).to(eq([]))
    end
  end

  context '#load_user_requests' do

    it 'loads onboarding requests' do
      allow_any_instance_of(described_class).to receive(:session).and_return(eob_created_by: nil)
      allow_any_instance_of(described_class).to receive(:params).and_return(eob_created_by: @account.users.last)
      allow(Offboarding::Template).to receive(:parent_template)
      load_user_requests
      expect(@test_object.instance_variable_get(:@parent_template_title)).to(be_nil)
    end
  end

  context 'branch coverage cases' do

    it '#set_default_actor' do
      allow(@test_object).to receive(:params).and_return({ actor_id: 1000 })
      @test_object.safe_send(:set_default_actor)
      expect(@test_object.instance_variable_get(:@actor_id)).to(eq(1000))
    end

    it '#load_request' do
      ob_id = @account.offboarding_requests.first.id
      @test_object.instance_variable_set(:@ob_id, ob_id)
      allow_any_instance_of(described_class).to receive(:scoper).and_return(@account.offboarding_requests)
      response = @test_object.safe_send(:load_request)
      expect(response.id).to(eq(ob_id))
    end

    it '#construct_software_data should set software_fields_data variable' do
      allow_any_instance_of(described_class).to receive(:construct_cmdb_data)
      @test_object.instance_variable_set(:@offboarding_request, @account.offboarding_requests.first)
      @test_object.instance_variable_set(:@software_form_actor, 12345)
      @test_object.safe_send(:construct_software_data)
      expect(@test_object.instance_variable_get(:@software_fields_data)).to(be_nil)
    end

    it '#construct_asset_data should set asset_fields_data variable' do
      allow_any_instance_of(described_class).to receive(:construct_cmdb_data)
      @test_object.instance_variable_set(:@offboarding_request, @account.offboarding_requests.first)
      @test_object.instance_variable_set(:@asset_form_actor, 12345)
      @test_object.safe_send(:construct_asset_data)
      expect(@test_object.instance_variable_get(:@asset_fields_data)).to(be_nil)
    end

    it '#construct_cmdb_data' do
      fields_data = {
        "{:id=>\"2062ed09-19c9-4dd1-9781-9cdf1ded7fa7\", :name=>\"actor_1\", :type=>1015, :label=>\"HR Form\", :text=>\"d0l2ttc3jfjdz5clga67\", :value=>nil, :field_options=>{}}" => [{id: 'ae-23', type:1015, label: 'test'}]
      }
      @test_object.safe_send(:construct_cmdb_data, @account.offboarding_asset_form, fields_data)
      expect(@test_object.instance_variable_get(:@field_data)).to(eq({ "ae-23" => nil }))
    end

    it '#load_lookup_values should return empty is field is nil' do
      response = @test_object.safe_send(:load_lookup_values, {}, nil)
      expect(response).to(be_nil)
    end

    it '#load_stakeholder_actors actor passed in param' do
      allow(@test_object).to receive(:params).and_return({ actor_id: Offboarding::Constants::INITIATOR })
      @test_object.safe_send(:load_stakeholder_actors)
      expect(@test_object.instance_variable_get(:@asset_form_actor)).to(eq(1))
    end

    it '#load_stakeholder_actors actor not passed in param' do
      allow(@test_object).to receive(:params).and_return({})
      allow_any_instance_of(Support::OffboardingRequestBuilderHelper).to receive(:offboarding_asset_form).and_return(@account.offboarding_asset_form)
      allow_any_instance_of(described_class).to receive(:offboarding_software_form).and_return(@account.offboarding_software_form)
      allow_any_instance_of(described_class).to receive(:active_actor).and_return(nil)
      @test_object.safe_send(:load_stakeholder_actors)
      expect(@test_object.instance_variable_get(:@asset_form_actor)).to(be_nil)
    end

    it '#get_value' do
      field_data = { id: '096f360f-a257-4bdb-b261-607e2211c53d', datasource: '1' }
      response = @test_object.safe_send(:get_value, field_data, [])
      expect(response).to(be_nil)

      response = @test_object.safe_send(:get_value, field_data, { value: 'test' })
      expect(response).to(eq({ id: nil, name: 'test' }))
    end

    it '#get_field_value_from_field_data @field_data should be empty when value is not present' do
      field_data = { id: 1, type: 1007 }
      @test_object.instance_variable_set(:@field_data, {})
      @test_object.safe_send(:get_field_value_from_field_data, field_data, {}, {})
      expect(@test_object.instance_variable_get(:@field_data)).to(eq({}))
    end

    it '#lookup_datasources_values' do
      allow(@test_object).to receive(:bo_values).and_return({})
      response = @test_object.safe_send(:lookup_datasources_values, {}, { bo_value: 'dummy_bo_value' }, {})
      expect(response).to(eq({}))
    end

    it '#get_item_lookup_field_resolved_value should call get_datasource_value when datasource is not a bo_lookup_datasource' do
      response = @test_object.safe_send(:get_item_lookup_field_resolved_value, 1, {})
      expect(response).to(be_nil)
    end

    it 'should construct_initiator_hash with visible initiator fields' do
      @test_object.instance_variable_set(:@actor_id, 12345)
      @test_object.instance_variable_set(:@asset_form_actor, 2)
      @test_object.instance_variable_set(:@offboarding_request, @account.offboarding_requests.first)
      allow_any_instance_of(Support::OffboardingRequestBuilderHelper).to receive(:offboarding_asset_form).and_return(@account.offboarding_asset_form)
      asset_visible_fields = @offboarding_request.initiator_data.field_data.map { |f| f["id"] }
      allow_any_instance_of(described_class).to receive(:initiator_ofb_field_data)
      allow_any_instance_of(SupportOffboardingControllerMethods).to receive(:visible_fields).and_return(asset_visible_fields)
      @test_object.safe_send(:construct_initiator_hash)
      expect(@test_object.instance_variable_get(:@initiator_hash)).to(eq({ field_data: nil, name: "Initiator" }))
    end

    it '#construct_initiator_hash' do
      @test_object.instance_variable_set(:@actor_id, 12345)
      @test_object.instance_variable_set(:@asset_form_actor, 2)
      @test_object.instance_variable_set(:@offboarding_request, @account.offboarding_requests.first)
      allow_any_instance_of(Support::OffboardingRequestBuilderHelper).to receive(:offboarding_asset_form).and_return(@account.offboarding_asset_form)
      allow_any_instance_of(described_class).to receive(:initiator_ofb_field_data)
      @test_object.safe_send(:construct_initiator_hash)
      expect(@test_object.instance_variable_get(:@initiator_hash)).to(eq({ field_data: nil, name: "Initiator" }))
    end

    it '#reminder_status' do
      @test_object.instance_variable_set(:@offboarding_request, @account.offboarding_requests.first)
      allow_any_instance_of(Offboarding::OffboardingRequest).to(receive(:submission_completed?))
      @test_object.safe_send(:reminder_status)
      expect(@test_object.instance_variable_get(:@reminder_status).values&.first).to(eq({status: nil, delegatee: nil}))

      allow(@test_object).to receive(:current_account).and_return(@account)
      allow_any_instance_of(Offboarding::OffboardingRequest).to(receive(:form_filled?))
      allow_any_instance_of(Offboarding::OffboardingRequest).to(receive(:request_data).and_return({ actors: { '12345' => { 'delegatee_id' => 100898 } } }))
      @test_object.safe_send(:reminder_status)
      expect(@test_object.instance_variable_get(:@reminder_status).values&.first).to(eq({status: nil, delegatee: nil}))
    end

  end

end
