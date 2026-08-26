# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Itam::ContractCiAssociationsController, type: :controller do
  routes { Itam::Engine.routes }

  include RolesHelper
  include Cmdb::CmdbTestHelper
  include WorkspacesHelper
  include WorkspaceHelper
  include DepartmentsTestHelper
  include JsonPattern

  before_all do
    @account.enable_itam_powered_from_device42!
  end

  after(:all) do
    @account.clear_itam_powered_from_device42!
  end

  before(:each) do
    setup
    stub_private_api
    @account.enable_itam_powered_from_device42!
  end

  let(:contract) do
    # Build a contract with a renewal so that joins(:renewals) scoper returns it
    create_contract(d42_vendor_id: 1, current_data_attributes: { status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:current], approver_id: @agent.id })
  end

  def wrap_cname(params)
    { contract: params }
  end

  context '#associate' do
    let(:config_items_url) { "#{Itam::ITAM_CONFIG['endpoint']}#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]}" }

    context 'validation errors from parameter validation' do
      before do
        stub_request(:get, config_items_url)
          .with(query: hash_including({ 'page' => '1', 'per_page' => '1000' }))
          .to_return(status: 200, body: { 'assets': [] }.to_json, headers: { 'Content-Type' => 'application/json' })
      end

      it 'returns 400 when device_ids is a String (datatype mismatch)' do
        put :associate, construct_params({ id: contract.display_id, type: 'itil_contracts' }, { asset_ids: [Time.now.to_i], device_ids: 'Time.now.to_i'})
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        errors = JSON.parse(response.body)['errors']
        expect(errors).to match_json_expression([bad_request_error_pattern('device_ids', nil, append_msg: 'The value provided is of type String.It should be of type Array', code: :datatype_mismatch)])
      end

      it 'returns 400 when all id arrays are present but empty' do
        put :associate, construct_params({ id: contract.display_id, type: 'itil_contracts' }, { asset_ids: [], device_ids: [], resource_ids: [], businessapp_ids: [] })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_array([hash_including('message' => 'At least one of asset_ids, device_ids, resource_ids, or businessapp_ids must be present and non-empty.')])
      end

      it 'returns 400 for invalid array values (negative id)' do
        put :associate, construct_params({ id: contract.display_id, type: 'itil_contracts' }, { asset_ids: [-1, 2] })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_array([hash_including('field' => 'asset_ids', 'message' => 'It should be of type Positive Integer', 'code' => 'invalid_value', 'nested_field' => 'asset_ids.[0]')])
      end
    end

    context 'delegator validation and response codes' do
      it 'returns 400 with only errors when all ids invalid and response empty' do
        stub_request(:get, config_items_url)
          .with(query: hash_including({ 'page' => '1', 'per_page' => '1000' }))
          .to_return(status: 200, body: { 'errors': [{ 'category': 'assets', 'id': 1, 'code': 'invalid_value', 'msg': "Assets with this id doesn't exist" }] }.to_json, headers: { 'Content-Type' => 'application/json' })

        put :associate, construct_params({ id: contract.display_id, type: 'itil_contracts' }, { asset_ids: [1] })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_array([hash_including('category' => 'assets', 'code' => 'invalid_value', 'id' => 1, 'msg' => "Assets with this id doesn't exist")])
      end

      it 'returns 207 and associates only valid ids when some invalid' do
        stub_request(:get, config_items_url)
          .with(query: hash_including({ 'page' => '1', 'per_page' => '1000' }))
          .to_return(status: 200, body: { 'assets': [{ 'asset_id': 2 }], 'errors': [{ 'category': 'assets', 'id': 1, 'code': 'invalid_value', 'msg': "Assets with this id doesn't exist" }] }.to_json, headers: { 'Content-Type' => 'application/json' })

        put :associate, construct_params({ id: contract.display_id, type: 'itil_contracts' }, { asset_ids: [1, 2] })
        expect(response).to have_http_status(207)
        expected_pairs = [[2, 2]]
        actual_pairs = contract.reload.contract_items.map { |r| [r.item_id, r.item_type] }
        expect(actual_pairs).to match_array(expected_pairs)
        expect(JSON.parse(response.body)['errors']).to match_array([hash_including('category' => 'assets', 'code' => 'invalid_value', 'id' => 1, 'msg' => "Assets with this id doesn't exist")])
      end
    end

    context 'successful association' do
      before do
        stub_request(:get, config_items_url)
          .with(query: hash_including({ 'page' => '1', 'per_page' => '1000' }))
          .to_return(status: 200, body: { 'assets': [{ 'asset_id': 1 }, { 'asset_id': 2 }] }.to_json, headers: { 'Content-Type' => 'application/json' })
      end

      it 'associates asset_ids and returns 200 with empty errors' do
        put :associate, construct_params({ id: contract.display_id, type: 'itil_contracts' }, { asset_ids: [1, 2] })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expected_pairs = [[1, 2], [2, 2]]
        actual_pairs = contract.reload.contract_items.map { |r| [r.item_id, r.item_type] }
        expect(actual_pairs).to match_array(expected_pairs)
      end

      it 'associates skipping existing asset associations' do
        contract.contract_items.create(item_id: 1, item_type: 2)
        current_contract_items = contract.contract_items.count
        put :associate, construct_params({ id: contract.display_id, type: 'itil_contracts' }, { asset_ids: [1, 2] })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        actual_contract_items = contract.reload.contract_items.count
        expect(actual_contract_items).to eq(current_contract_items + 1)
      end

      it 'associates assets when contract has existing items of different types' do
        # Create existing items with different item_types to cover filter_map else block
        contract.contract_items.create(item_id: 10, item_type: 3) # device type
        contract.contract_items.create(item_id: 20, item_type: 4) # resource type
        current_contract_items = contract.contract_items.count

        put :associate, construct_params({ id: contract.display_id, type: 'itil_contracts' }, { asset_ids: [1, 2] })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }  # Should add 2 new asset associations (item_type: 2) without affecting existing different types
        actual_contract_items = contract.reload.contract_items.count
        expect(actual_contract_items).to eq(current_contract_items + 2)
        # Verify the different item types are still present
        item_types = contract.contract_items.pluck(:item_type).uniq.sort
        expect(item_types).to match_array([2, 3, 4]) # asset, device, resource
      end
    end

    context 'delegator empty parsed response error' do
      it 'returns 400 when Device42 response is empty hash' do
        reader_instance = instance_double(Itam::Services::Cmdb::ConfigItemsReader)
        allow(Itam::Services::Cmdb::ConfigItemsReader).to receive(:new).and_return(reader_instance)
        allow(reader_instance).to receive(:list).with({}, [], {}).and_return({})

        put :associate, construct_params({ id: contract.display_id, type: 'itil_contracts' }, { asset_ids: [1, 2] })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_array([hash_including('message' => 'Parsed response is empty hash in the response, Something went wrong at D42')])
      end
    end

    context 'not found and permission scope' do
      it 'returns 404 when contract not found by display_id' do
        put :associate, construct_params({ id: Time.now.to_i, type: 'itil_contracts' }, { asset_ids: [1] })
        expect(response).to have_http_status(404)
        expect(response.body).to be_empty
      end
    end
  end
end
