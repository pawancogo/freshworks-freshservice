require_relative("../../spec_helper")
require_relative("./service/shared_index_tests")
require(Rails.root.join('components/ams/spec/helpers/ams/configs_helper.rb'))
module Asset
  RSpec.describe AssetCandidatesController, type: :controller, v2_controller: true do
    routes { Asset::Engine.routes }
    include(AssetCandidatesTestHelper)
    include(Cmdb::CmdbTestHelper)
    include(JsonPattern)
    include(Ams::ConfigsHelper)
    include(WorkspaceTestHelper)
    include(GroupHelper)
    include(ControllerTestHelper)
    include FreshreleaseHelper

    let(:auth_header) do
      generate_fr_jwt
    end

    before do
      setup
      stub_private_api
      @account.features.alert_management.create
      save_alert_config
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

    include_examples 'shared_index_tests' do

    end
    ServiceConstants.services_features.each do |feature|
      define_method("test_index_without_#{feature}_feature") do
        begin
          (@account.features.public_send(feature).destroy
          @account.reload
          get(:index, controller_params)
          assert_response(403)
          match_json(request_error_pattern(:require_feature, :feature => "Cmdb,Alert Management,Service Awareness")))
        ensure
          (@account.features.public_send(feature).create
          @account.reload)
        end
      end
    end
    it("index with no candidates") do
      get(:index, controller_params)
      assert_response(200)
      actual_response = parse_response(response.body)
      meta_hash = { :total_items => 0, :total_pages => 1, :current_page => 1, :dismissed_candidates_count => 0 }
      expected_response = asset_candidates_index_pattern([], meta_hash)
      expect(actual_response).to(eq(expected_response))
    end
    it("index") do
      asset_candidates = FactoryBot.create_list(:asset_candidates, 3)
      get(:index, controller_params)
      assert_response(200)
      actual_response = parse_response(response.body)
      meta_hash = { :total_items => 3, :total_pages => 1, :current_page => 1, :dismissed_candidates_count => 0 }
      expected_response = asset_candidates_index_pattern(asset_candidates.reverse, meta_hash)
      expect(actual_response).to(eq(expected_response))
    end
    it("index with agent having assigned items access") do
      begin
        (view_ci_role = create_role(:name => Faker::Name.name, :privilege_list => (["manage_tickets", "0", "view_ci", "", "edit_note_own", "0", "0", "0"]))
        agent_params = { :active => true, :user_roles_attributes => ([{ :role_id => view_ci_role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["assigned_items"], :group_id => nil }]) }
        agent = add_agent_to_account(@account, agent_params)
        add_users_to_primary_workspace
        login_as(agent.user)
         request.headers['Authorization'] = "Token #{auth_header}"
         request.headers['run-as-user'] = agent.user.email
        allow_any_instance_of(User).to(receive(:privileged_workspaces_groups_by_scope).and_return(:assigned => ({ :ws => ([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]) })))
        asset_candidates = FactoryBot.create_list(:asset_candidates, 3)
        get(:index, controller_params)
        assert_response(200)
        actual_response = parse_response(response.body)
        meta_hash = { :total_items => 3, :total_pages => 1, :current_page => 1, :dismissed_candidates_count => 0 }
        expected_response = asset_candidates_index_pattern(asset_candidates.reverse, meta_hash)
        expect(actual_response).to(eq(expected_response)))
      ensure

      end
    end
    it("index with agent having assigned group access") do
      begin
        (new_group = create_group(@account)
        group_asset_role = create_role(:name => Faker::Name.name, :privilege_list => ([:manage_tickets, :view_ci]))
        agent = add_agent_to_account(@account, :role => group_asset_role.id, :active => true, :group_id => new_group.id)
        add_users_to_primary_workspace
        login_as(agent.user)
         request.headers['Authorization'] = "Token #{auth_header}"
         request.headers['run-as-user'] = agent.user.email
        allow_any_instance_of(User).to(receive(:privileged_workspaces_groups_by_scope).and_return(:group => ({ :ws => ([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]), :gp => ([new_group.id]) })))
        asset_candidates = FactoryBot.create_list(:asset_candidates, 3)
        get(:index, controller_params)
        assert_response(200)
        actual_response = parse_response(response.body)
        meta_hash = { :total_items => 3, :total_pages => 1, :current_page => 1, :dismissed_candidates_count => 0 }
        expected_response = asset_candidates_index_pattern(asset_candidates.reverse, meta_hash)
        expect(actual_response).to(eq(expected_response)))
      ensure

      end
    end
    it("index to list active candidates") do
      asset_candidates = FactoryBot.create_list(:asset_candidates, 3)
      asset_candidates.last.update(:deleted => true)
      get(:index, controller_params)
      assert_response(200)
      actual_response = parse_response(response.body)
      meta_hash = { :total_items => 2, :total_pages => 1, :current_page => 1, :dismissed_candidates_count => 1 }
      expected_response = asset_candidates_index_pattern(asset_candidates[(0..-2)].reverse, meta_hash)
      expect(actual_response).to(eq(expected_response))
    end
    it("index to list unmapped candidates") do
      begin
        (asset_candidates = FactoryBot.create_list(:asset_candidates, 3)
        service_ci = FactoryBot.create(:cmdb_config_item, ci_type_id: Cmdb::CiType.services.id)
        asset_candidates.last.update(:asset_id => service_ci.id)
        get(:index, controller_params)
        assert_response(200)
        actual_response = parse_response(response.body)
        meta_hash = { :total_items => 2, :total_pages => 1, :current_page => 1, :dismissed_candidates_count => 0 }
        expected_response = asset_candidates_index_pattern(asset_candidates[(0..-2)].reverse, meta_hash)
        expect(actual_response).to(eq(expected_response)))
      ensure
        service_ci.destroy
      end
    end
    it("index for pagination") do
      asset_candidates = FactoryBot.create_list(:asset_candidates, 3)
      get(:index, controller_params(:per_page => 1, :page => 3))
      assert_response(200)
      actual_response = parse_response(response.body)
      meta_hash = { :total_items => 3, :total_pages => 3, :current_page => 3, :dismissed_candidates_count => 0 }
      expected_response = asset_candidates_index_pattern([asset_candidates.first], meta_hash)
      expect(actual_response).to(eq(expected_response))
    end
    def list_dismissed_candidate_with_empty_response
      get(:index, controller_params(:trashed => true))
      assert_response(200)
      actual_response = parse_response(response.body)
      meta_hash = { :total_items => 0, :total_pages => 1, :current_page => 1, :dismissed_candidates_count => 0 }
      expected_response = asset_candidates_index_pattern([], meta_hash)
      assert_equal(expected_response, actual_response)
    end
    def list_dismissed_candidate
      FactoryBot.create(:asset_candidates)
      asset_candidates = FactoryBot.create_list(:dismissed_asset_candidates, 3)
      get(:index, controller_params(:trashed => true))
      assert_response(200)
      actual_response = parse_response(response.body)
      meta_hash = { :total_items => 3, :total_pages => 1, :current_page => 1, :active_candidates_count => 2 }
      expected_response = asset_candidates_index_pattern(asset_candidates.reverse, meta_hash)
      assert_equal(expected_response, actual_response)
    end
    def list_dismissed_candidate_with_pagination
      asset_candidates = FactoryBot.create_list(:dismissed_asset_candidates, 3)
      get(:index, controller_params(:per_page => 1, :page => 3, :trashed => true))
      assert_response(200)
      actual_response = parse_response(response.body)
      meta_hash = { :total_items => 3, :total_pages => 3, :current_page => 3, :active_candidates_count => 0 }
      expected_response = asset_candidates_index_pattern([asset_candidates.first], meta_hash)
      assert_equal(expected_response, actual_response)
    end
    def list_dismissed_candidate_with_invalid_value_for_trashed
      get(:index, controller_params(:trashed => Faker::Lorem.characters(number: 5)))
      assert_response(400)
      match_json([bad_request_error_pattern(:trashed, "It should be of type Boolean", :code => :datatype_mismatch)])
    end
    it("index with only count") do
      begin
        (asset_candidates = FactoryBot.create_list(:asset_candidates, 3)
        FactoryBot.create(:dismissed_asset_candidates)
        service_ci = FactoryBot.create(:cmdb_config_item, ci_type_id: Cmdb::CiType.services.id)
        asset_candidates.last.update(:asset_id => service_ci.id)
        get(:index, controller_params(:only => "count"))
        assert_response(200)
        expected_response = { :asset_candidates => ([]), :meta => ({ :count => 2 }) }
        match_json(expected_response))
      ensure
        service_ci.destroy
      end
    end
    it("index with only count when no unmapped candidates are present") do
      begin
        (service_ci = FactoryBot.create(:cmdb_config_item, ci_type_id: Cmdb::CiType.services.id)
        FactoryBot.create(:asset_candidates).update(asset_id: service_ci.id)
        get(:index, controller_params(:only => "count"))
        assert_response(200)
        expected_response = { :asset_candidates => ([]), :meta => ({ :count => 0 }) }
        match_json(expected_response))
      ensure
        service_ci.destroy
      end
    end
    it("index with invalid value for only") do
      get(:index, controller_params(:only => Faker::Lorem.characters(number: 5)))
      assert_response(400)
      match_json([bad_request_error_pattern(:only, nil, :prepend_msg => "It should be one of these values: 'count'", :code => :invalid_value)])
    end
    it("dismiss") do
      asset_candidates = FactoryBot.create(:asset_candidates)
      delete(:dismiss, controller_params(:id => asset_candidates.id))
      assert_response(204)
      expect(asset_candidates.reload.deleted).to(eq(true))
    end
    it("dismiss non integer value") do
      delete(:dismiss, controller_params(:id => "a"))
      assert_response(404)
    end
    it("dismiss invalid integer value") do
      delete(:dismiss, controller_params(:id => -10))
      assert_response(404)
    end
    it("dismiss with no privilege") do
      begin
        (asset_candidate = FactoryBot.create(:asset_candidates)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_ci, nil, :options => ({ :workspace_id => nil, :account_level_access => false })).and_return(false)
        expect_any_instance_of(User).to receive(:privilege?).with(:manage_ci, nil, :options => ({ :workspace_id => nil, :account_level_access => false })).at_most(:once)
        delete(:dismiss, controller_params(:id => asset_candidate.id))
        assert_response(403))
      ensure

      end
    end
    it("associate asset with valid service id") do
      begin
        (allow_any_instance_of(Ams::ProxyService).to(receive(:perform).and_return([]))
        asset_candidate = FactoryBot.create(:asset_candidates)
        service_asset = create_config_item(:ci_type_id => @account.ci_types.services.id)
        put(:associate_asset, construct_params(:id => asset_candidate.id, :service_id => service_asset.id))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_candidates_show_pattern(asset_candidate.reload)
        expect(asset_candidate.asset_id).to(eq(service_asset.id))
        expect(actual_response).to(eq(expected_response)))
      ensure
        service_asset.destroy

      end
    end
    it("associate asset of dismissed candidate") do
      begin
        (allow_any_instance_of(Ams::ProxyService).to(receive(:perform).and_return([]))
        asset_candidate = FactoryBot.create(:asset_candidates, deleted: true)
        service_asset = create_config_item(:ci_type_id => @account.ci_types.services.id)
        put(:associate_asset, construct_params(:id => asset_candidate.id, :service_id => service_asset.id))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = asset_candidates_show_pattern(asset_candidate.reload)
        expect(asset_candidate.asset_id).to(eq(service_asset.id))
        expect(actual_response).to(eq(expected_response)))
      ensure
        service_asset.destroy

      end
    end
    it("associate asset with non integer service id") do
      asset_candidate = FactoryBot.create(:asset_candidates)
      put(:associate_asset, construct_params(:id => asset_candidate.id, :service_id => "invalid"))
      assert_response(400)
      match_json([bad_request_error_pattern("service_id", nil, :code => :datatype_mismatch, :append_msg => "The value provided is of type String.It should be of type Positive Integer")])
    end
    it("associate asset with non service id") do
      begin
        (asset_candidate = FactoryBot.create(:asset_candidates)
        non_service_asset = create_config_item(:ci_type_id => @account.ci_types.consumable.id)
        put(:associate_asset, construct_params(:id => asset_candidate.id, :service_id => non_service_asset.id))
        assert_response(404))
      ensure
        non_service_asset.destroy
      end
    end
    it("associate non active service") do
      begin
        (asset_candidate = FactoryBot.create(:asset_candidates)
        service_asset = create_config_item(:ci_type_id => @account.ci_types.services.id)
        @account.features.service_awareness.destroy
        service_asset.update(:deleted => true)
        @account.features.service_awareness.create
        put(:associate_asset, construct_params(:id => asset_candidate.id, :service_id => service_asset.id))
        assert_response(404))
      ensure
        service_asset.destroy
      end
    end
    it("associate asset with no service id") do
      asset_candidate = FactoryBot.create(:asset_candidates)
      put(:associate_asset, construct_params(:id => asset_candidate.id))
      assert_response(400)
      match_json([bad_request_error_pattern("service_id", :missing_field)])
    end
    it("associate asset with no privilege") do
      begin
        (asset_candidate = FactoryBot.create(:asset_candidates)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_ci, nil, :options => ({ :workspace_id => nil, :account_level_access => false })).and_return(false)
        expect_any_instance_of(User).to receive(:privilege?).with(:manage_ci, nil, :options => ({ :workspace_id => nil, :account_level_access => false })).at_most(:once)
        put(:associate_asset, controller_params(:id => asset_candidate.id, :service_id => Faker::Number.number(digits: 1)))
        assert_response(403))
      ensure

      end
    end
    it("associate asset should call link asset candidate service") do
      begin
        (allow_any_instance_of(Ams::ProxyService).to(receive(:perform).and_return([]))
        asset_candidate = FactoryBot.create(:asset_candidates)
        service_asset = create_config_item(:ci_type_id => @account.ci_types.services.id)
        expect_any_instance_of(Ams::LinkAssetCandidateService).to receive(:initialize).once.and_return("")
        expect_any_instance_of(Ams::LinkAssetCandidateService).to receive(:link_asset_candidate).once.and_return("")
        put(:associate_asset, construct_params(:id => asset_candidate.id, :service_id => service_asset.id)))
      ensure
        service_asset.destroy

      end
    end
    it("index should not list asset candidates from archived workspace") do
      begin
        (add_users_to_primary_workspace
        deleted_workspace = create_workspace(:state => Workspace::WORKSPACE_STATE[:archived], :primary => false)
        asset_candidates, _archived_workspace_asset_candidate = FactoryBot.create_list(:asset_candidates, 3), FactoryBot.create(:asset_candidates, workspace_id: deleted_workspace.display_id)
        get(:index, controller_params)
        assert_response(200)
        meta_hash = { :total_items => 3, :total_pages => 1, :current_page => 1, :dismissed_candidates_count => 0 }
        match_json(asset_candidates_index_pattern(asset_candidates, meta_hash)))
      end
    end
    it("dismiss asset candidate in archived workspace") do
      begin
        deleted_workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:archived], primary: false)
        archived_workspace_asset_candidate = FactoryBot.create(:asset_candidates, workspace_id: deleted_workspace.display_id)
        delete(:dismiss, controller_params(id: archived_workspace_asset_candidate.id))
        assert_response(404)
      end
    end
    it("associate asset with valid service id in archived workspace") do
      begin
        (allow_any_instance_of(Ams::ProxyService).to(receive(:perform).and_return([]))
        add_users_to_primary_workspace
        deleted_workspace = create_workspace(:state => Workspace::WORKSPACE_STATE[:archived], :primary => false)
        asset_candidate = FactoryBot.create(:asset_candidates)
        service_asset = create_config_item(:ci_type_id => @account.ci_types.services.id, :workspace_id => deleted_workspace.display_id)
        put(:associate_asset, construct_params(:id => asset_candidate.id, :service_id => service_asset.id))
        assert_response(404))
      ensure
        service_asset.destroy
      end
    end
    after do
      @account.features.alert_management.destroy
      @account.features.service_awareness.destroy
      Cmdb::AssetCandidate.destroy_all
    end
  end
end
