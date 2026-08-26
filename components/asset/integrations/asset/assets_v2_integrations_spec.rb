# frozen_string_literal: true

require_relative '../../../../spec/integration_spec_helper'

# Device42 channel API — resolve workspace_id from group_id (D42-46589)
# FreshRelease: TC-61828048 (create), TC-61828049 (update), TC-61828050 (mismatch)

DEVICE42_ASSETS_PATH = '/api/channel/device42/assets'

RSpec.describe 'Device42 channel assets - workspace and group resolution', type: :request do
  include IntegrationTestHelpers
  include WorkspaceTestHelper
  include GroupHelper

  before_all do
    @account = make_account_current
    secret = Psych.load_file(
      Rails.root.join('config/service_configs.yml')
    )[Rails.env]['service_configs']['device_42']
    body = {
      iss: 'device_42',
      iat: (Time.now.utc.to_f * 1000).to_i,
      exp: ((Time.now.utc + 7.days).to_f * 1000).to_i,
      aud: 'Freshservice'
    }
    @device42_token = JWT.encode(body, secret)
  end

  let(:device42_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => "Token #{@device42_token}"
    }
  end

  before do
    @account.make_current
    host! @account.full_domain
    enable_feature(:cmdb) unless @account.features_included?(:cmdb)
    allow(Account.current).to receive(:multi_workspace_mode?).and_return(true)
    Sidekiq::Testing.fake!
  end

  after do
    Sidekiq::Testing.inline!
    Account.reset_current_account
    Workspace.reset_current
  end

  def asset_services_type_id
    Cmdb::CiType.services.id
  end

  def post_device42_asset(**attrs)
    post DEVICE42_ASSETS_PATH,
         params: { asset: attrs }.to_json,
         headers: device42_headers
  end

  def put_device42_asset(display_id, **attrs)
    put "#{DEVICE42_ASSETS_PATH}/#{display_id}",
        params: { asset: attrs }.to_json,
        headers: device42_headers
  end

  describe 'POST /api/channel/device42/assets' do
    it 'creates an asset and resolves workspace_id from group_id when workspace_id is omitted',
       testID: 'TC-61828048' do
      asset_name = "d42_asset_#{SecureRandom.hex(6)}"
      test_workspace = create_workspace(primary: false)
      grp = create_group(@account, workspace_id: test_workspace.display_id)

      post_device42_asset(
        name: asset_name,
        asset_type_id: asset_services_type_id,
        group_id: grp.id
      )

      expect(response).to have_http_status(:created)
      asset_response = JSON.parse(response.body)['asset']
      aggregate_failures do
        expect(asset_response['workspace_id']).to eq(test_workspace.display_id)
        expect(asset_response['group_id']).to eq(grp.id)
      end
    end

    it 'does not create an asset when workspace_id and group_id belong to different workspaces',
       testID: 'TC-61828050' do
      asset_name = "d42_asset_#{SecureRandom.hex(6)}"
      primary_ws = Workspace.primary_workspace
      other_workspace = create_workspace(primary: false)
      grp = create_group(@account, workspace_id: other_workspace.display_id)

      post_device42_asset(
        name: asset_name,
        asset_type_id: asset_services_type_id,
        group_id: grp.id,
        workspace_id: primary_ws.display_id
      )

      expect(response).to have_http_status(:bad_request)
      json_response = JSON.parse(response.body)
      group_error = json_response['errors'].find { |e| e['field'] == 'group_id' }
      expect(group_error['message']).to include('do not exist in the workspace')
    end
  end

  describe 'PUT /api/channel/device42/assets/:id' do
    it 'does not auto-resolve workspace_id from group_id when workspace_id is omitted',
       testID: 'TC-61828049' do
      primary_ws = Workspace.primary_workspace
      test_workspace = create_workspace(primary: false)
      primary_grp = create_group(@account, workspace_id: primary_ws.display_id)
      target_grp = create_group(@account, workspace_id: test_workspace.display_id)
      asset_name = "d42_asset_#{SecureRandom.hex(6)}"

      post_device42_asset(
        name: asset_name,
        asset_type_id: asset_services_type_id,
        group_id: primary_grp.id,
        workspace_id: primary_ws.display_id
      )
      expect(response).to have_http_status(:created)
      display_id = JSON.parse(response.body)['asset']['display_id']

      put_device42_asset(display_id, group_id: target_grp.id)

      expect(response).to have_http_status(:bad_request)
      json_response = JSON.parse(response.body)
      group_error = json_response['errors'].find { |e| e['field'] == 'group_id' }
      expect(group_error['message']).to include('do not exist in the workspace')
    end
  end
end
