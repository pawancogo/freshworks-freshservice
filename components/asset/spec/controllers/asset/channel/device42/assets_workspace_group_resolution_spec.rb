# frozen_string_literal: true

# Workspace/group resolution for Device42 assets API (#create).
# Split from channel/device42/assets_controller_spec.rb for faster, isolated runs (D42-46589).
require_relative('../../../../spec_helper')
module Asset
  RSpec.describe Asset::Channel::Device42::AssetsController, type: :controller, v2_controller: true do
    routes { Asset::Engine.routes }
    include(ResponseFormatHelper)
    include(JsonPattern)
    include(ControllerTestHelper)
    include(Asset::AssetsTestHelper)
    include(WorkspaceTestHelper)
    include(GroupHelper)

    before_all do
      secret = Psych.load_file(
        Rails.root.join('config/service_configs.yml')
      )[Rails.env]['service_configs']['device_42']
      body = {
        "iss": 'device_42',
        "iat": (Time.now.utc.to_f * 1000).to_i,
        "exp": ((Time.now.utc + 7.days).to_f * 1000).to_i,
        "aud": 'Freshservice'
      }
      @token = JWT.encode(body, secret)
    end

    before(:each) do
      setup
      request.headers['Authorization'] = "Token #{@token}"
    end

    let(:asset_type_id) { Cmdb::CiType.services.id }
    let(:asset_name) { "d42_ws_grp_#{SecureRandom.hex(4)}" }

    context '#create' do
      # One workspace + two groups for all examples (secondary ws group reused for resolve + mismatch).
      before_all do
        Account.first.make_current
        @secondary_workspace = create_workspace(primary: false, seed_template_data: false)
        @secondary_grp = create_group(Account.current, workspace_id: @secondary_workspace.display_id)
        @primary_grp = create_group(Account.current, workspace_id: Workspace.primary_workspace.display_id)
      end

      context 'when account is in multi-workspace mode' do
        before(:each) do
          allow(Account.current).to receive(:multi_workspace_mode?).and_return(true)
        end

        it 'creates asset and sets workspace from group when workspace_id is omitted' do
          post_create_asset(group_id: @secondary_grp.id)
          expect_created_asset_with(
            workspace_id: @secondary_workspace.display_id,
            group_id: @secondary_grp.id
          )
        end

        it 'creates asset when workspace_id is blank and resolves workspace from group' do
          post_create_asset(group_id: @secondary_grp.id, workspace_id: '')
          expect_created_asset_with(
            workspace_id: @secondary_workspace.display_id,
            group_id: @secondary_grp.id
          )
        end

        it 'returns validation error when workspace_id does not match group workspace' do
          primary_ws = Workspace.primary_workspace
          post_create_asset(group_id: @secondary_grp.id, workspace_id: primary_ws.display_id)
          assert_response(400)
          match_json([
            bad_request_error_pattern(
              'group_id',
              :group_workspace_mismatch,
              group: @secondary_grp.id,
              workspace: primary_ws.display_id,
              code: :invalid_value
            )
          ])
        end
      end

      context 'when account is in single-workspace mode' do
        before(:each) do
          allow(Account.current).to receive(:multi_workspace_mode?).and_return(false)
        end

        it 'creates asset and sets workspace from group when workspace_id is omitted' do
          post_create_asset(group_id: @primary_grp.id)
          expect_created_asset_with(
            workspace_id: Workspace.primary_workspace.display_id,
            group_id: @primary_grp.id
          )
        end
      end
    end

    def post_create_asset(**attrs)
      post(:create, construct_params(name: asset_name, asset_type_id: asset_type_id, **attrs))
    end

    def expect_created_asset_with(workspace_id:, group_id:)
      assert_response(201)
      asset_response = parse_response(response.body)['asset']
      expect(asset_response['workspace_id']).to eq(workspace_id)
      expect(asset_response['group_id']).to eq(group_id)
    end
  end
end
