# frozen_string_literal: true
require_relative '../../spec_helper'
require_relative '../shared_examples/ci_associations_shared_examples'

RSpec.describe Itam::ReleaseCiAssociationsController, type: :controller do
  routes { Itam::Engine.routes }

  include Itil::ReleaseHelper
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
    @account.enable_itam_powered_from_device42!
  end

  let(:release) { create_release }
  let(:user) { add_test_agent(@account) }

  def wrap_cname(params)
    { release: params }
  end

  # Use shared examples for associated_cis and disassociate
  include_examples 'associated_cis action behavior', :release, :release_id
  include_examples 'disassociate action behavior', :release, :release_id
  include_examples 'Block new APIs if the itam_powered_from_device42 flag is disabled', :release, :release_id

  context '#associate' do
    before do
      stub_request(:get, "#{Itam::ITAM_CONFIG['endpoint']}#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]}")
        .with(query: hash_including({ 'page' => '1', 'per_page' => '1000' }))
        .to_return(
          status: 200,
          body: { 'assets': [
            { 'asset_id': 1, },
            { 'asset_id': 2, }
          ]}.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )
    end

    it 'should verify D42 cmdb request invalid device ids value sent as String' do
      put :associate, construct_params({ release_id: release.display_id, type: 'itil_releases' }, { asset_ids: [Time.now.to_i], device_ids: 'Time.now.to_i'})
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      errors = JSON.parse(response.body)['errors']
      expect(errors).to match_json_expression([bad_request_error_pattern('device_ids', nil, append_msg: 'The value provided is of type String.It should be of type Array', code: :datatype_mismatch)])
    end

    it 'should associate asset_ids' do
      put :associate, construct_params({ release_id: release.display_id, type: 'itil_releases' }, {asset_ids: [1, 2]})
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expected_pairs = [
        [1, 1], [2, 1],   # asset_ids
      ]
      actual_pairs = release.cmdb_requests.map { |r| [r.item_id, r.item_type] }
      expect(actual_pairs).to match_array(expected_pairs)
    end

    it 'should render error on associating invalid asset_ids' do
      put :associate, construct_params({ release_id: release.display_id, type: 'itil_releases' },  {asset_ids: [-1, 2]} )
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_array([hash_including('field' => 'asset_ids', 'message' => 'It should be of type Positive Integer', 'code' => 'invalid_value', 'nested_field' => 'asset_ids.[0]')])
    end
  end
end
