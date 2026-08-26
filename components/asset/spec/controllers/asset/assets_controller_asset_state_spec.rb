# frozen_string_literal: true

require_relative('../../spec_helper')
module Asset
  RSpec.describe AssetsController, type: :controller, v2_controller: true do
    routes { Asset::Engine.routes }
    include(ResponseFormatHelper)
    include(Asset::AssetsTestHelper)
    include(JsonPattern)
    include(ControllerTestHelper)
    include(WorkspaceTestHelper)

    before(:each) do
      setup
      login_as(@user)
      stub_public_api
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
      allow_any_instance_of(Account).to receive(:has_sandbox?).and_return(true)
      allow_any_instance_of(Account).to receive(:sandbox_account_id).and_return(@account.id)
    end

    before_all do
      User.first.make_current
      @primary_workspace = Workspace.primary_workspace.make_current
      @ci_role = create_role(privilege_list: (%w(view_ci manage_ci delete_ci)), scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'])
      ws_info = {
        workspace_info: [{ workspace_id: @primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: @ci_role.id, role_type: 2 }] }]
      }
      @user ||= add_test_esm_agent(@account, ws_info)
    end

    it('create with valid asset state as id') do
      asset_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id
      product = create_itil_product(ci_type_id: asset_type_id, status: 1)
      asset_state = Cmdb::CiTypeFieldValues.find_by(name: 'In Use').id
      type_fields_hash = { "product_#{asset_type_id}": product.id, "asset_state_#{asset_type_id}": asset_state.to_s }
      post(:create, construct_params(name: asset_name, asset_type_id: asset_type_id, type_fields: type_fields_hash))
      assert_response(201)
      product.destroy
    end
  end
end
