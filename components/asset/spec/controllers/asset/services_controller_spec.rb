require_relative("../../spec_helper")
require_relative("./service/create_tests")
require_relative("./service/index_tests")
require_relative("./service/trash_tests")
require(Rails.root.join('components/ams/spec/helpers/ams/configs_helper.rb'))
module Asset
  RSpec.describe ServicesController, type: :controller, v2_controller: true do
    routes { Asset::Engine.routes }
    include(ResponseFormatHelper)
    include(Asset::AssetsTestHelper)
    include(ServicesTestHelper)
    include(JsonPattern)
    include(ControllerTestHelper)
    include(WorkspaceTestHelper)
    include(Ticket::TicketsTestHelper)
    include(Ams::ConfigsHelper)
    include FreshreleaseHelper

    let(:auth_header) do
      generate_fr_jwt
    end

    before do
      setup
      common_setup
    end
    def common_setup
      User.first.make_current
      stub_private_api
      @account.features.display_alert_management.create
      @account.features.service_awareness.create
      @agent = add_agent(@account, { user_roles_attributes: [role_id: @account.roles.agent_role.id] }).make_current
    end

    before(:each) do
      Current.private_api = true
      @agent.make_current
      @request.headers['Authorization'] = "Token #{auth_header}"
      @request.headers['run-as-user'] = @agent.email
      @request.env['HTTP_ACCEPT'] = 'application/json'
    end

    include_examples 'trash_tests' do

    end
    include_examples 'create_tests' do

    end
    include_examples 'index_tests' do

    end

    it("update without type fields") do
      asset_type_id = Cmdb::CiType.services.id
      asset = create_config_item(:ci_type_id => asset_type_id)
      new_asset_name = Faker::Lorem.words(number: 1).join
      put(:update, construct_params(:id => asset.display_id, :name => new_asset_name))
      assert_response(200)
      asset = Cmdb::ConfigItem.find_by(:id => asset)
      actual_response = parse_response(response.body)
      expected_response = service_show_pattern(asset, true)
      expect(actual_response).to(eq(expected_response))
      asset.destroy
    end
    it("update with type fields") do
      begin
        (asset_type_id = Cmdb::CiType.services.id
        asset = create_config_item(:ci_type_id => asset_type_id)
        custom_field = create_ci_type_field(:ci_type_id => asset_type_id)
        new_asset_name = Faker::Lorem.words(number: 1).join
        type_fields_hash = { custom_field.name => Faker::Lorem.words(number: 1).join }
        put(:update, construct_params(:id => asset.display_id, :name => new_asset_name, :type_fields => type_fields_hash))
        assert_response(200)
        asset = Cmdb::ConfigItem.find_by(:id => asset)
        actual_response = parse_response(response.body)
        expected_response = service_show_pattern(asset, true)
        expect(actual_response).to(eq(expected_response))
        asset.destroy)
      ensure
        custom_field.destroy
      end
    end
    it("update without type fields via form data") do
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      asset_type_id = Cmdb::CiType.services.id
      asset = create_config_item(:ci_type_id => asset_type_id)
      new_asset_name = "#{Faker::Lorem.words(number: 1).join}"
      put(:update, construct_params(:id => asset.display_id, :name => new_asset_name))
      assert_response(200)
      asset = Cmdb::ConfigItem.find_by(:id => asset)
      actual_response = parse_response(response.body)
      expected_response = service_show_pattern(asset, true)
      expect(actual_response).to(eq(expected_response))
      asset.destroy
    end
    it("update with type fields via form data") do
      begin
        (@request.env["CONTENT_TYPE"] = "multipart/form-data"
        asset_type_id = Cmdb::CiType.services.id
        asset = create_config_item(:ci_type_id => asset_type_id)
        custom_field = create_ci_type_field(:ci_type_id => asset_type_id)
        type_fields_hash = { custom_field.name => ("#{Faker::Lorem.words(number: 1).join}") }
        put(:update, construct_params(:id => asset.display_id, :name => ("#{Faker::Lorem.words(number: 1).join}"), :type_fields => type_fields_hash))
        assert_response(200)
        asset.reload
        actual_response = parse_response(response.body)
        expected_response = service_show_pattern(asset, true)
        expect(actual_response).to(eq(expected_response))
        asset.destroy)
      ensure
        custom_field.destroy
      end
    end
    it("update with attachments") do
      allow_any_instance_of(DataTypeValidator).to(receive(:valid_type?).and_return(true))
      @request.env['CONTENT_TYPE'] = 'multipart/form-data'
      ci_type_id = Cmdb::CiType.services.id
      asset = create_config_item(ci_type_id: ci_type_id)
      att1 = generate_attachment
      post(:update, construct_params(id: asset.display_id, attachments: ([att1.id])))
      assert_response(200)
      asset.reload
      expect(asset).to_not(be_nil)
      expect(ci_type_id).to(eq(asset.ci_type_id))
      expect((asset.attachments.count == 1)).to(be_truthy)
      asset.destroy
    end
    it("update for invalid service") do
      rand_id = Time.now.to_i
      new_asset_name = Faker::Lorem.words(number: 1).join
      put(:update, construct_params(:id => rand_id, :name => new_asset_name))
      assert_response(404)
    end
    it("update with invalid field") do
      asset_type_id = Cmdb::CiType.services.id
      asset = create_config_item(:ci_type_id => asset_type_id)
      put(:update, construct_params(:id => asset.display_id, :invalid_param => "invalid"))
      assert_response(400)
      match_json([bad_request_error_pattern("invalid_param", :invalid_field)])
      asset.destroy
    end
    it("update for trashed service") do
      asset_type_id = Cmdb::CiType.services.id
      asset = create_config_item(:ci_type_id => asset_type_id)
      asset.update(:deleted => true, :from_services => true)
      put(:update, construct_params(:id => asset.display_id, :name => Faker::Lorem.words(number: 1).join))
      assert_response(400)
      match_json([bad_request_error_pattern("id", nil, :code => :invalid_value, :prepend_msg => "Cannot perform this action on asset in trash")])
      asset.destroy
    end
    it("update with health as operational and shm post ga enabled") do
      begin
        (asset = create_config_item(:ci_type_id => Cmdb::CiType.services.id)
        put(:update, construct_params(:id => asset.display_id, :type_fields => ({ :"health_#{Cmdb::CiType.services.id}" => Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_VALUE[:operational].titleize })))
        assert_response(200)
        asset.reload
        expect(asset.health).to(eq(Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:operational])))
      ensure
      end
    end
    it("update with health as operational and shm post ga disabled") do
      asset = create_config_item(:ci_type_id => Cmdb::CiType.services.id)
      put(:update, construct_params(:id => asset.display_id, :type_fields => ({ :"health_#{Cmdb::CiType.services.id}" => Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_VALUE[:operational].titleize })))
      assert_response(200)
      asset.reload
      expect(asset.health).to(eq(Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:operational]))
    end
    it("update with health as needs attention and shm post ga enabled") do
      begin
        (asset = create_config_item(:ci_type_id => Cmdb::CiType.services.id)
        put(:update, construct_params(:id => asset.display_id, :type_fields => ({ :"health_#{Cmdb::CiType.services.id}" => Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_VALUE[:needs_attention].titleize })))
        assert_response(200)
        asset.reload
        expect(asset.health).to(eq(Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention])))
      ensure
      end
    end
    it("update with health as needs attention and shm post ga disabled") do
      asset = create_config_item(:ci_type_id => Cmdb::CiType.services.id)
      put(:update, construct_params(:id => asset.display_id, :type_fields => ({ :"health_#{Cmdb::CiType.services.id}" => Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_VALUE[:needs_attention].titleize })))
      assert_response(200)
      asset.reload
      expect(asset.health).to(eq(Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:needs_attention]))
    end
    it("update with invalid health and shm post ga enabled") do
      begin
        (asset = create_config_item(:ci_type_id => Cmdb::CiType.services.id)
        put(:update, construct_params(:id => asset.display_id, :type_fields => ({ :"health_#{Cmdb::CiType.services.id}" => 0 })))
        assert_response(400)
        match_json([bad_request_error_pattern("health_#{Cmdb::CiType.services.id}", :not_included, :list => Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_KEY.values.map(&:titleize).join(","))]))
      ensure
      end
    end
    it("show") do
      asset_type_id = Cmdb::CiType.services.id
      asset = create_config_item(:ci_type_id => asset_type_id)
      get(:show, controller_params(:id => asset.display_id))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = service_show_pattern(asset, false)
      expect(actual_response).to(eq(expected_response))
    end
    it("show with sideloads") do
      begin
        (asset_type_id = Cmdb::CiType.services.id
        custom_field = create_ci_type_field(:ci_type_id => asset_type_id, :field_type => "custom_dropdown", :col_type => "dropdown")
        asset = create_config_item(:ci_type_id => asset_type_id)
        sideloads = ["type_fields"]
        get(:show, controller_params(:id => asset.display_id, :include => sideloads.join(",")))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = service_show_pattern(asset, true)
        expect(actual_response).to(eq(expected_response)))
      ensure
        custom_field.destroy
      end
    end
    it("show with invalid sideloads") do
      asset_type_id = Cmdb::CiType.services.id
      asset = create_config_item(:ci_type_id => asset_type_id)
      sideloads = ["problems"]
      get(:show, controller_params(:id => asset.display_id, :include => sideloads.join(",")))
      assert_response(400)
      match_json([bad_request_error_pattern("include", :not_included, :list => AssetConstants::SIDE_LOADING.join(", "))])
    end
    it("show with invalid fields") do
      asset_type_id = Cmdb::CiType.services.id
      asset = create_config_item(:ci_type_id => asset_type_id)
      get(:show, controller_params(:id => asset.display_id, :invalid_field => "dummy"))
      assert_response(400)
      match_json([bad_request_error_pattern("invalid_field", :invalid_field)])
    end
    it("show with empty include field") do
      asset_type_id = Cmdb::CiType.services.id
      asset = create_config_item(:ci_type_id => asset_type_id)
      sideloads = [""]
      get(:show, controller_params(:id => asset.display_id, :include => sideloads.join(",")))
      assert_response(400)
      match_json([bad_request_error_pattern("include", :not_included, :list => AssetConstants::SIDE_LOADING.join(", "))])
    end
    it("show invalid id") do
      asset_type_id = Cmdb::CiType.services.id
      create_config_item(:ci_type_id => asset_type_id)
      get(:show, controller_params(:id => 0))
      assert_response(404)
    end
    it("show deleted") do
      asset_type_id = Cmdb::CiType.services.id
      asset = create_config_item(:ci_type_id => asset_type_id)
      asset.update(:deleted => true, :from_services => true)
      get(:show, controller_params(:id => asset.display_id))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = service_show_pattern(asset, false)
      expect(actual_response).to(eq(expected_response))
    end
    it("show service belonging to archived workspace") do
      begin
        (deleted_workspace = create_workspace(:state => Workspace::WORKSPACE_STATE[:archived], :primary => false)
        deleted_workspace_asset = create_config_item(:workspace_id => deleted_workspace.display_id, :ci_type_id => Cmdb::CiType.services.id)
        get(:show, controller_params(:id => deleted_workspace_asset.display_id))
        assert_response(403))
      end
    end
    it("show service belonging to active workspace") do
      begin
        (asset_type_id = Cmdb::CiType.services.id
        asset = create_config_item(:ci_type_id => asset_type_id, :workspace_id => Workspace.primary_workspace.display_id)
        get(:show, controller_params(:id => asset.display_id))
        assert_response(200)
        match_json(service_show_pattern(asset, false)))
      end
    end
    it("destroy for invalid item") do
      delete(:destroy, controller_params(:id => -1))
      assert_response(404)
    end
    it("destroy for items with empty mandatory fields") do
      begin
        (asset = create_config_item(:ci_type_id => @account.ci_types.services.id)
        mandatory_field = set_field_as_mandatory(:name => "location")
        delete(:destroy, controller_params(:id => asset.display_id))
        assert_response(204))
      ensure
        mandatory_field.destroy
      end
    end
    it("update without type fields for service in workspace without privilege") do
      begin
        (workspace = Workspace.primary_workspace
        asset_type_id = Cmdb::CiType.services.id
        asset = create_config_item(:ci_type_id => asset_type_id, :workspace_id => workspace.display_id)
        new_asset_name = Faker::Lorem.words(number: 1).join
        test_agent = add_test_esm_agent(@account)
        login_as(test_agent)
        put(:update, construct_params(:id => asset.display_id, :name => new_asset_name))
        assert_response(403))
      end
    end
    it("update asset in archived workspace") do
      begin
        deleted_workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:archived], primary: false)
        deleted_workspace_asset = create_config_item(:workspace_id => deleted_workspace.display_id, :ci_type_id => Cmdb::CiType.services.id)
        put(:update, construct_params(:id => deleted_workspace_asset.display_id, :name => "asdfsa"))
        assert_response(403)
      end
    end
    private
    # Adding this method to reduce Rubocop ABC as this is used only for one particular test only.
    def generate_bulk_services_for_filter(service_ci_type)
      custom_ci_type = create_ci_type(:parent_ci_type_id => service_ci_type, :ancestry => service_ci_type.id, :ancestry_depth => 1)
      assets_array = []
      (assets_array << create_config_item(:ci_type_id => service_ci_type.id))
      (assets_array << create_config_item(:ci_type_id => @account.ci_types.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:business_service]).id))
      (assets_array << create_config_item(:ci_type_id => @account.ci_types.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:sales_service]).id))
      (assets_array << create_config_item(:ci_type_id => custom_ci_type.id))
      [custom_ci_type, assets_array]
    end
  end
end
