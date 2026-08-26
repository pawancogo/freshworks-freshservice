# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Support::Catalog::Items::PlaceOrder do
  include Catalog::ItemHelper

  context 'validate lookup field params' do
    before(:each) do
      @test_instance = Object.new.extend(Support::Catalog::Items::PlaceOrder)
      @account = Account.current
      @test_instance.instance_variable_set('@service_request', @account.service_requests.build)
    end

    # legacy style - "1,2"
    it 'should validate multi lookup field params in legacy style' do
      category = create_service_category
      item_with_multiselect_lookup_field = create_service_item_with_multiselect_lookup_field(category.id)
      req_data = get_multiselect_lookup_field_data_values(item_with_multiselect_lookup_field.fields)
      req_data.each do |k, v|
        req_data[k] = v.is_a?(Array) ? v.reject(&:blank?).join(',') : v
      end
      @test_instance.safe_send(:validate_lookup_field_params, item_with_multiselect_lookup_field, { 'requested_item_value_attributes' => req_data })
      sr = @test_instance.instance_variable_get('@service_request')
      expect(sr.errors.size).to eq(0)
    end

    it 'should validate multi lookup field params in legacy style with invalid values' do
      category = create_service_category
      item_with_multiselect_lookup_field = create_service_item_with_multiselect_lookup_field(category.id)
      req_data = get_multiselect_lookup_field_data_values(item_with_multiselect_lookup_field.fields)
      req_data.each do |k, v|
        req_data[k] = v.is_a?(Array) ? v.reject(&:blank?).join(',') : v
      end
      req_data[req_data.keys.last] = '0'
      @test_instance.safe_send(:validate_lookup_field_params, item_with_multiselect_lookup_field, { 'requested_item_value_attributes' => req_data })
      sr = @test_instance.instance_variable_get('@service_request')
      expect(sr.errors.size).to eq(1)
    end

    # ember style - [1, 2]
    it 'should validate multi lookup field params in ember style' do
      category = create_service_category
      item_with_multiselect_lookup_field = create_service_item_with_multiselect_lookup_field(category.id)
      req_data = get_multiselect_lookup_field_data_values(item_with_multiselect_lookup_field.fields)
      @test_instance.safe_send(:validate_lookup_field_params, item_with_multiselect_lookup_field, { 'requested_item_value_attributes' => req_data })
      sr = @test_instance.instance_variable_get('@service_request')
      expect(sr.errors.size).to eq(0)
    end

    it 'should validate multi lookup field params in ember style with innvalid values' do
      category = create_service_category
      item_with_multiselect_lookup_field = create_service_item_with_multiselect_lookup_field(category.id)
      req_data = get_multiselect_lookup_field_data_values(item_with_multiselect_lookup_field.fields)
      req_data[req_data.keys.last] = [0]
      @test_instance.safe_send(:validate_lookup_field_params, item_with_multiselect_lookup_field, { 'requested_item_value_attributes' => req_data })
      sr = @test_instance.instance_variable_get('@service_request')
      expect(sr.errors.size).to eq(1)
    end
  end

  context 'validate ITAM lookup field params' do
    before(:each) do
      RequestStore.clear!
      @test_instance = Object.new.extend(Support::Catalog::Items::PlaceOrder)
      @account = Account.current
      @test_instance.instance_variable_set('@service_request', @account.service_requests.build)
    end

    it 'return when ITAM feature is disabled' do
      @account.clear_itam_powered_from_device42!
      category = create_service_category
      item_without_itam_lookup_field = create_service_item_with_assets_lookup_fields(category.id)
      req_data = get_multiselect_lookup_field_data_values(item_without_itam_lookup_field.fields)
      @test_instance.safe_send(:validate_lookup_field_params, item_without_itam_lookup_field, { 'requested_item_value_attributes' => req_data })
      sr = @test_instance.instance_variable_get('@service_request')
      expect(sr.errors.size).to eq(0)
    end

    it 'writes itam lookup field values to request store when itam asset datasource lookup fields are present during SR creation' do

      sample_id1 = Faker::Number.number(digits: 1)
      sample_id2 = Faker::Number.number(digits: 1)
      url = "#{Itam::ITAM_CONFIG['endpoint']}#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]}"
      stub_request(:get, url).with(query: hash_including({ 'page' => '1', 'per_page' => '1000' })).to_return(status: 200, body: { 'assets': [{ 'asset_id': sample_id1, }, { 'asset_id': sample_id2, }]}.to_json, headers: { 'Content-Type' => 'application/json' })
      @account.enable_itam_powered_from_device42!
      category = create_service_category
      item_with_itam_lookup_field = create_service_item_with_itam_assets_lookup_fields(category.id)
      req_data = {}
      item_with_itam_lookup_field.fields.each do |field|
        req_data[field.name] = sample_id1
      end
      @test_instance.safe_send(:validate_lookup_field_params, item_with_itam_lookup_field, { 'requested_item_value_attributes' => req_data })

      sr = @test_instance.instance_variable_get('@service_request')
      expect(sr.errors.size).to eq(0)
    end

    it 'writes itam lookup field values to request store when both legacy and itam asset datasource lookup fields are present during SR creation' do
      sample_id1 = Faker::Number.number(digits: 1)
      sample_id2 = Faker::Number.number(digits: 1)
      url = "#{Itam::ITAM_CONFIG['endpoint']}#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]}"
      stub_request(:get, url).with(query: hash_including({ 'page' => '1', 'per_page' => '1000' })).to_return(status: 200, body: { 'assets': [{ 'asset_id': sample_id1, 'department_id': 1}, { 'asset_id': sample_id2, 'department_id': 1 }]}.to_json, headers: { 'Content-Type' => 'application/json' })
      @account.enable_itam_powered_from_device42!
      category = create_service_category
      item_with_itam_lookup_field = create_service_item_with_both_assets_and_itam_assets_lookup_fields(category.id)
      req_data = {}
      item_with_itam_lookup_field.fields.each do |field|
        req_data[field.name] = sample_id1 if field.field_options['data_source'] == LookupFields::Constants::ITAM_DATA_SOURCES_BY_TOKEN[:itam_assets].to_s
        req_data[field.name] = nil if field.field_options['data_source'] == LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets].to_s
      end
      req_data['cf_assets_field_1'] = sample_id2
      @test_instance.safe_send(:validate_lookup_field_params, item_with_itam_lookup_field, { 'requested_item_value_attributes' => req_data })

      sr = @test_instance.instance_variable_get('@service_request')
      expect(sr.errors.size).to eq(0)
    end
  end
  context 'child creation' do
    let(:workspace_id) { Faker::Number.number(digits: 2) }

    before(:each) do
      @test_instance = Object.new.extend(Support::Catalog::Items::PlaceOrder)
      @test_instance.instance_variable_set('@service_request', Account.current.service_requests.build)
      @test_instance.instance_variable_set('@item', Account.current.catalog_items.first)
      allow(@test_instance).to receive(:current_account).and_return(Account.current)
      allow(@test_instance).to receive(:current_user).and_return(Account.current.users.first)
    end

    context 'with workspace id', account_mode: :msp do
      before(:each) do
        test_params = { requested_item_values: { '1' => { selected: true, item_id: @account.catalog_items.first.id } }, workspace_id: workspace_id }
        @test_instance.define_singleton_method(:params) { test_params }
        @test_instance.safe_send(:store_requested_items_values)
        Itil::CreateChildTickets.jobs.clear
      end

      it 'enqueues child creation with workspace id' do
        @test_instance.safe_send(:enqueue_child_creation)
        expect(Itil::CreateChildTickets.jobs.size).to eq(1)
        expect(Itil::CreateChildTickets.jobs.first['args'][0]['workspace_id']).to eq(workspace_id)
      end
    end

    context 'without workspace id' do
      before(:each) do
        test_params = { requested_item_values: { '1' => { selected: true, item_id: @account.catalog_items.first.id } } }
        @test_instance.define_singleton_method(:params) { test_params }
        @test_instance.safe_send(:store_requested_items_values)
        Itil::CreateChildTickets.jobs.clear
      end

      it 'enqueues child creation without workspace id' do
        @test_instance.safe_send(:enqueue_child_creation)
        expect(Itil::CreateChildTickets.jobs.size).to eq(1)
        expect(Itil::CreateChildTickets.jobs.first['args'][0]['workspace_id']).to eq(nil)
      end
    end
  end

  def get_multiselect_lookup_field_data_values(fields)
    req_data = {}
    fields.each do |field|
      association = LookupFields::Constants::ACCOUNT_ASSOCIATIONS[LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source]]
      req_data[field.name] = field.data_source.eql?(3) ? @account.send(association).where('helpdesk_agent = 1').sample(2).map(&:id) : @account.send(association).sample(2).map(&:id)
    end
    req_data
  end
end
