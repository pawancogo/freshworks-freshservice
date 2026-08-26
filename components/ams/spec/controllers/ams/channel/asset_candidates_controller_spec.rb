require_relative("../../../spec_helper")
module Ams
  module Channel
    RSpec.describe AssetCandidatesController, type: :controller, v2_controller: true do
      routes { Ams::Engine.routes }
      include(AssetCandidatesHelper)
      include(JsonPattern)
      include(WorkspaceTestHelper)
      include Ams::ConfigsHelper
      @@before_all_run = false
      before do
        setup
        @account.features.service_awareness.create
        create_alert_config
        stub_private_api
        @controller.request.env["HTTP_AUTHORIZATION"] = auth_token
        common_setup
      end
      def common_setup
        return if @@before_all_run
        Cmdb::AssetCandidate.destroy_all
        @@before_all_run = true
      end
      def wrap_cname(params)
        { :asset_candidate => params }
      end
      def create_alert_config
        ams_workspace = Workspace.primary_workspace.make_current
        Config.clear_cache_for(:alert_management)
        return Config.alert_management(Workspace.current) if Config.alert_management(Workspace.current)
        Config.alert_management = {
          ams_account_id: rand(1..10),
          secret: SecureRandom.hex(140),
          url: SecureRandom.hex(140),
          workspace: ams_workspace,
        }
        Config.alert_management(ams_workspace)
      end
      Asset::ServiceConstants.services_features.each do |feature|
        define_method("test_create_without_#{feature}_feature") do
          begin
            @account.features.public_send(feature).destroy
            @account.reload
            params = FactoryBot.attributes_for(:asset_candidates, workspace_id: Workspace.primary_workspace_display_id).except(:source_type)
            post(:create, construct_params(params))
            assert_response(403)
            match_json(request_error_pattern(:require_feature, feature: 'Cmdb,Alert Management,Service Awareness'))
          ensure
            (@account.features.public_send(feature).create
            @account.reload)
          end
        end
      end
      it("create with valid params") do
        allow_any_instance_of(described_class).to receive(:authenticate_request).and_return(true)
        params = FactoryBot.attributes_for(:asset_candidates, workspace_id: Workspace.primary_workspace_display_id).except(:source_type)
        post(:create, construct_params(params))
        assert_response(201)
        asset_candidate = Cmdb::AssetCandidate.find_by(:discovered_asset_name => params[:discovered_asset_name])
        match_json(asset_candidate_response(asset_candidate))
      end
      it("create when service name exists") do
        begin
          allow_any_instance_of(described_class).to receive(:authenticate_request).and_return(true)
          asset_candidate = FactoryBot.create(:asset_candidates)
          params = FactoryBot.attributes_for(:asset_candidates, source_id: asset_candidate.source_id, discovered_asset_name: asset_candidate.discovered_asset_name, workspace_id: Workspace.primary_workspace_display_id).except(:source_type)
          post(:create, construct_params(params))
          assert_response(422)
          match_json([bad_request_error_pattern('discovered_asset_name', 'It should be a unique value', code: :duplicate_value)])
        ensure
          asset_candidate.destroy
        end
      end
      it("create when service name exists with different source id") do
        begin
          allow_any_instance_of(described_class).to receive(:authenticate_request).and_return(true)
          source_id = Faker::Number.between(from: 1, to: 9_999_999)
          discovered_asset_name = Faker::Lorem.word
          FactoryBot.create(:asset_candidates, source_id: source_id, discovered_asset_name: discovered_asset_name)
          params = FactoryBot.attributes_for(:asset_candidates, discovered_asset_name: discovered_asset_name, workspace_id: Workspace.primary_workspace_display_id).except(:source_type)
          post(:create, construct_params(params))
          assert_response(201)
          asset_candidate = Cmdb::AssetCandidate.find_by(:discovered_asset_name => params[:discovered_asset_name], :source_id => params[:source_id])
          match_json(asset_candidate_response(asset_candidate))
        ensure
          asset_candidate.destroy
        end
      end
      it("create with no source id") do
        allow_any_instance_of(described_class).to receive(:authenticate_request).and_return(true)
        params = FactoryBot.attributes_for(:asset_candidates, workspace_id: Workspace.primary_workspace_display_id).except(:source_type, :source_id)
        post(:create, construct_params(params))
        assert_response(422)
        match_json([bad_request_error_pattern("source_id", :missing_field)])
      end
      it("create with no discovered asset name") do
        allow_any_instance_of(described_class).to receive(:authenticate_request).and_return(true)
        params = FactoryBot.attributes_for(:asset_candidates, workspace_id: Workspace.primary_workspace_display_id).except(:source_type)
        params.delete(:discovered_asset_name)
        post(:create, construct_params(params))
        assert_response(422)
        match_json([bad_request_error_pattern("discovered_asset_name", :missing_field)])
      end
      it("create with empty discovered asset name") do
        allow_any_instance_of(described_class).to receive(:authenticate_request).and_return(true)
        params = FactoryBot.attributes_for(:asset_candidates, discovered_asset_name: '', workspace_id: Workspace.primary_workspace_display_id).except(:source_type)
        post(:create, construct_params(params))
        assert_response(422)
        match_json([bad_request_error_pattern("discovered_asset_name", "", :prepend_msg => "It should not be blank as this is a mandatory field", :code => :invalid_value)])
      end
      it("create with no meta") do
        allow_any_instance_of(described_class).to receive(:authenticate_request).and_return(true)
        params = FactoryBot.attributes_for(:asset_candidates, workspace_id: Workspace.primary_workspace_display_id).except(:source_type)
        params.delete(:meta)
        post(:create, construct_params(params))
        assert_response(422)
        match_json([bad_request_error_pattern("meta", :missing_field)])
      end
      it("create with no asset mapping id") do
        allow_any_instance_of(described_class).to receive(:authenticate_request).and_return(true)
        params = FactoryBot.attributes_for(:asset_candidates, workspace_id: Workspace.primary_workspace_display_id).except(:source_type)
        params[:meta].delete(:asset_mapping_id)
        post(:create, construct_params(params))
        assert_response(422)
        match_json([bad_request_error_pattern("meta", "", :prepend_msg => "It should not be blank as this is a mandatory field", :code => :invalid_value)])
      end
      it("create with discovered asset name exceeding length") do
        allow_any_instance_of(described_class).to receive(:authenticate_request).and_return(true)
        params = FactoryBot.attributes_for(:asset_candidates, discovered_asset_name: Faker::Lorem.characters(number: 500), workspace_id: Workspace.primary_workspace_display_id).except(:source_type)
        post(:create, construct_params(params))
        assert_response(422)
        match_json([bad_request_error_pattern("discovered_asset_name", :too_long_too_short, :max_count => 255, :min_count => 1, :current_count => 500, :element_type => :characters, :code => :invalid_value)])
      end
      it("create with invalid datatype") do
        allow_any_instance_of(described_class).to receive(:authenticate_request).and_return(true)
        params = FactoryBot.attributes_for(:asset_candidates, source_id: 'abc', discovered_asset_name: 1, meta: ({ asset_mapping_id: '1' }), workspace_id: Workspace.primary_workspace_display_id).except(:source_type)
        post(:create, construct_params(params))
        assert_response(422)
        match_json([bad_request_error_pattern("source_id", "The value provided is of type String.It should be of type Integer", :code => :datatype_mismatch), bad_request_error_pattern("discovered_asset_name", "The value provided is of type Integer.It should be of type String", :code => :datatype_mismatch), bad_request_error_pattern_with_nested_field("meta", "asset_mapping_id", "It should be of type Integer", :code => :datatype_mismatch)])
      end
      it("create with invalid auth token") do
        @controller.request.env["HTTP_AUTHORIZATION"] = "TOKEN lorem"
        post(:create, construct_params(FactoryBot.attributes_for(:asset_candidates, workspace_id: Workspace.primary_workspace_display_id).except(:source_type)))
        assert_response(401)
      end
      it("create with xss script in request payload") do
        allow_any_instance_of(described_class).to receive(:authenticate_request).and_return(true)
        params = FactoryBot.attributes_for(:asset_candidates, workspace_id: Workspace.primary_workspace_display_id).except(:source_type)
        params[:discovered_asset_name] = "<script>alert(1)</script>"
        post(:create, construct_params(params))
        assert_response(201)
        asset_candidate = Cmdb::AssetCandidate.find_by(:discovered_asset_name => "alert(1)")
        expect(asset_candidate.discovered_asset_name).to(eq("alert(1)"))
        match_json(asset_candidate_response(asset_candidate))
      end
      [:cmdb, :alert_management, :service_awareness].each do |feature|
        define_method("test_create_without_#{feature}_feature") do
          begin
            @account.features.public_send(feature).destroy
            @account.reload
            params = FactoryBot.attributes_for(:asset_candidates, workspace_id: Workspace.primary_workspace_display_id).except(:source_type)
            post(:create, construct_params(params))
            assert_response(403)
            match_json(request_error_pattern(:require_feature, feature: 'Cmdb,Alert Management,Service Awareness'))
          ensure
            (@account.features.public_send(feature).create
            @account.reload)
          end
        end
      end
      it("create when service name exists with same workspace id") do
        begin
          allow_any_instance_of(described_class).to receive(:authenticate_request).and_return(true)
          source_id = Faker::Number.between(from: 1, to: 9_999_999)
          discovered_asset_name = Faker::Lorem.word
          workspace = create_workspace(:state => Workspace::WORKSPACE_STATE[:active], :primary => false)
          FactoryBot.create(:asset_candidates, discovered_asset_name: discovered_asset_name, source_id: source_id, workspace_id: workspace.display_id)
          params = FactoryBot.attributes_for(:asset_candidates, discovered_asset_name: discovered_asset_name, source_id: source_id, workspace_id: Workspace.primary_workspace_display_id).except(:source_type)
          params[:workspace_id] = workspace.display_id
          post(:create, construct_params(params))
          assert_response(422)
          match_json([bad_request_error_pattern('discovered_asset_name', 'It should be a unique value', code: :duplicate_value)])
        ensure
          workspace.destroy
        end
      end
      it("create when service name exists with different workspace id") do
        begin
          allow_any_instance_of(described_class).to receive(:authenticate_request).and_return(true)
          discovered_asset_name = Faker::Lorem.word
          workspaces = []
          2.times do
            (workspaces << create_workspace(:state => Workspace::WORKSPACE_STATE[:active], :primary => false))
          end
          FactoryBot.create(:asset_candidates, discovered_asset_name: discovered_asset_name, source_id: Faker::Number.between(from: 1, to: 9_999_999), workspace_id: workspaces.first.display_id)
          params = FactoryBot.attributes_for(:asset_candidates, discovered_asset_name: discovered_asset_name, workspace_id: Workspace.primary_workspace_display_id).except(:source_type)
          params[:workspace_id] = workspaces.last.display_id
          post(:create, construct_params(params))
          assert_response(201)
          asset_candidate = Cmdb::AssetCandidate.find_by(:discovered_asset_name => params[:discovered_asset_name], :source_id => params[:source_id], :workspace_id => params[:workspace_id])
          match_json(asset_candidate_response(asset_candidate))
        ensure
          workspaces.each { |workspace| workspace.destroy }
        end
      end
      after do
        Cmdb::AssetCandidate.destroy_all
        @account.features.service_awareness.destroy
        stub_public_api
      end
    end
  end
end
