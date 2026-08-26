# frozen_string_literal: true
require_relative '../../spec_helper'
require_relative '../shared_examples/ci_associations_shared_examples'

RSpec.describe Itam::ChangeCiAssociationsController, type: :controller do
  routes { Itam::Engine.routes }

  include Itil::ChangeHelper
  include RolesHelper
  include Cmdb::CmdbTestHelper
  include WorkspacesHelper
  include WorkspaceHelper
  include DepartmentsTestHelper
  include JsonPattern
  include Itam::AssociatedCisTestHelper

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

  let(:change) { create_change }
  let(:user) { add_test_agent(@account) }

  # Use shared examples for associated_cis and disassociate
  include_examples 'associated_cis action behavior', :change, :change_id
  include_examples 'disassociate action behavior', :change, :change_id
  include_examples 'Block new APIs if the itam_powered_from_device42 flag is disabled', :change, :change_id
  after(:each) do
    stub_public_api
  end

  HEALTH_STATUSES = %w(Impacted Operational)

  def build_impacts_response(ids, generate_empty = false)
    {
      'meta' => {
        'page' => 1,
        'total_count' => 30,
        'per_page' => 30
      },
      'associations' => generate_empty ? [] : ids.map do |id|
        {
          'type' => 'businessapp',
          'id' => id.to_s,
          'name' => "asset_#{id}",
          'level' => 1,
          'health_status' => HEALTH_STATUSES.sample
        }
      end
    }
  end

  context '#associate' do
    let(:url) { "#{Itam::ITAM_CONFIG['endpoint']}#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]}" }
    before do
      stub_request(:get, url).with(query: hash_including({ 'page' => '1', 'per_page' => '1000' })).to_return(status: 200, body: { 'assets': [{ 'asset_id': 1, }, { 'asset_id': 2, }]}.to_json, headers: { 'Content-Type' => 'application/json' })
    end
    it 'should verify D42 cmdb request invalid device ids value sent as String' do
      put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { asset_ids: [Time.now.to_i], device_ids: 'Time.now.to_i'})
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      errors = JSON.parse(response.body)['errors']
      expect(errors).to match_json_expression([bad_request_error_pattern('device_ids', nil, append_msg: 'The value provided is of type String.It should be of type Array', code: :datatype_mismatch)])
    end

    it 'should associate asset_ids' do
      put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, {asset_ids: [1, 2]})
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expected_pairs = [
        [1, 1], [2, 1],   # asset_ids
      ]
      actual_pairs = change.cmdb_requests.map { |r| [r.item_id, r.item_type] }
      expect(actual_pairs).to match_array(expected_pairs)
    end

    it 'should render error on associating invalid asset_ids' do
      put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' },  {asset_ids: [-1, 2]} )
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_array([hash_including('field' => 'asset_ids', 'message' => 'It should be of type Positive Integer', 'code' => 'invalid_value', 'nested_field' => 'asset_ids.[0]')])
    end

    it 'should render error on associating At least one of asset_ids, device_ids, resource_ids, or businessapp_ids must be present and non-empty' do
      put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, {asset_ids: [], device_ids: [], resource_ids: [], businessapp_ids: []})
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_array([hash_including('message' => 'At least one of asset_ids, device_ids, resource_ids, or businessapp_ids must be present and non-empty.')])
    end

    it 'should render error on associating Parsed response is empty hash in the response, Something went wrong at D42' do
      reader_instance = instance_double(Itam::Services::Cmdb::ConfigItemsReader)
      allow(Itam::Services::Cmdb::ConfigItemsReader).to receive(:new).and_return(reader_instance)
      allow(reader_instance).to receive(:list).with({}, [], {}).and_return({})
      put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, {asset_ids: [1, 2]})
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_array([hash_including('message' => 'Parsed response is empty hash in the response, Something went wrong at D42')])
    end
  end

  context '#associate with invalid ids and empty response with 400' do
    let(:url) { "#{Itam::ITAM_CONFIG['endpoint']}#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]}" }
    before do
      stub_request(:get, url).with(query: hash_including({ 'page' => '1', 'per_page' => '1000' })).to_return(status: 200, body: { 'errors': [{ 'category': 'assets', 'id': 1, 'code': 'invalid_value', 'msg': "Assets with this id doesn't exist" }]}.to_json, headers: { 'Content-Type' => 'application/json' })
    end

    it 'should have only invalid_ids in response when associating invalid asset_ids' do
      put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, {asset_ids: [1]})
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_array([hash_including('category' => 'assets', 'code' => 'invalid_value', 'id' => 1, 'msg' => "Assets with this id doesn't exist")])
    end
  end

  context '#associate with invalid ids and few asset ids with 207' do
    let(:url) { "#{Itam::ITAM_CONFIG['endpoint']}#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]}" }
    before do
      stub_request(:get, url).with(query: hash_including({ 'page' => '1', 'per_page' => '1000' })).to_return(status: 200, body: {'assets': [{ 'asset_id': 2, }], 'errors': [{ 'category': 'assets', 'id': 1, 'code': 'invalid_value', 'msg': "Assets with this id doesn't exist" }]}.to_json, headers: { 'Content-Type' => 'application/json' })
    end

    it 'should have only invalid_ids in response when associating invalid asset_ids' do
      put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, {asset_ids: [1, 2]})
      expect(response).to have_http_status(207)
      expected_pairs = [
        [2, 1],   # asset_ids
      ]
      actual_pairs = change.cmdb_requests.map { |r| [r.item_id, r.item_type] }
      expect(actual_pairs).to match_array(expected_pairs)
      expect(JSON.parse(response.body)['errors']).to match_array([hash_including('category' => 'assets', 'code' => 'invalid_value', 'id' => 1, 'msg' => "Assets with this id doesn't exist")])
    end
  end

  context '#associate with related service impacts' do
    let(:url) { "#{Itam::ITAM_CONFIG['endpoint']}#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]}" }
    before do
      two_impacts = build_impacts_response([11, 12])
      allow(Itam::Services::Cmdb::ImpactedServicesReader).to receive(:new).and_return(double('Reader1', list: two_impacts))
      stub_request(:get, url).with(query: hash_including({ 'page' => '1', 'per_page' => '1000' })).to_return(status: 200, body: { 'assets': [{ 'asset_id': 1, }]}.to_json, headers: { 'Content-Type' => 'application/json' })
    end

    it 'should associate relevant impacts upon association of CI' do
      Sidekiq::Testing.inline! { put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { asset_ids: [1] }) }
      itam_requests = Account.current.device42_cmdb_requests
      expect(response.code.to_i).to be(200)
      expect(itam_requests.size).to be(3)
    end

    it 'should disassociate CI and subsequently clear its associated impacts' do
      Sidekiq::Testing.inline! { put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { asset_ids: [1] }) }
      itam_user_request = Account.current.device42_cmdb_requests.where('added_by = ? AND item_id=?', Itam::Cmdb::Request::ADDED_BY[:user], 1).first
      itam_user_request.reanalyse_impacts = true
      Sidekiq::Testing.inline! { itam_user_request.destroy! }
      itam_requests = Account.current.device42_cmdb_requests
      expect(itam_requests.size).to be(0)
    end
  end
end
