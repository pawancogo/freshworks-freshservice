require_relative '../../spec_helper'
require 'sidekiq/testing'

describe Itil::ScanAgentsUiController do
	include Cmdb::DiscoveryHelper
	include Cmdb::CmdbTestHelper
	include Cmdb::ProductHelper
	include WorkspaceHelper
	include GroupHelper

	setup :activate_authlogic

	before_all do
		RequestStore.clear!
		@account.reload
		@global_workspace = Workspace.primary_workspace.make_current
		@account.reload.make_current
		@view_ci_role = create_role({
			name: 'CI Viewer Role',
			privilege_list: %w(view_ci view_admin),
			role_type: Role::ROLE_TYPES[:data]
		})
		@admin_role = @account.roles.find_by(name: 'Account Admin')
		accessible_workspace = @global_workspace
		ws_info = {
			workspace_info: [
				{ workspace_id: accessible_workspace.display_id, observer_of: [], member_of: [], roles:[{ role_id: @view_ci_role.id }] },
				{ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles:[{ role_id: @admin_role.id }] }
			]
		}
		@agent = add_test_esm_agent(@account, ws_info)
	end

	before do
		log_in(@agent)
		S3Helper.enable_s3_stubs
		CloudAdapter::Storage.store(
			"#{@account.id}/fs-mac-agent-4.2.0.tar.gz",
			'mac agent installer fixture',
			S3_CONFIG[:assets_discovery_bucket]
		)
	end

  class Response
    attr_accessor :body, :status, :response_headers

    def initialize(body)
      @body = body
      @status = 200
      @response_headers = {}
    end
  end

	describe "#index" do

		it "should load the Index page as HTML with scan Agents" do
			@account.scan_agents.reload.destroy_all
			scan_agents_count = create_scan_agents(1).count
			get :index, :format => 'html'
			expect(response).to be_successful
			assigns[:items_count].should be_eql scan_agents_count
			response.body.should =~ /Agent/
		end

		describe '#save_onboarding_progress' do
		  before(:each) do
		    Config.destroy_nuo_progress!
		    Config.clear_cache_for(:nuo_progress)
		    @account.scan_agents.reload.destroy_all
		  end

		  context 'when can_save_progress? returns false' do
		    it 'should not save onboarding guide progress' do
		      allow(controller).to receive(:can_save_progress?).and_return(false)
		      get :index, format: :html
		      response.should be_successful
		      expect(Config.nuo_progress).to be_nil
		    end
		  end
		   context 'when can_save_progress? returns true' do
		    it 'should save onboarding guide progress' do
		      allow(controller).to receive(:can_save_progress?).and_return(true)
		      get :index, format: :html
		      response.should be_successful
		      expect(Config.nuo_progress[:config]['recommended_features']['asset_management']).to include({'automate_asset_discovery' => true})
		    end
		  end
		end
	end

	describe "#filter_scan_agents" do
		before_all do
			Sidekiq::Testing.inline! do
				@account.scan_agents.reload.destroy_all
				@items = create_scan_agents(5)
			end
		end

		it "should fetch scan agents as JSON" do
			post :filter_scan_agents, :format => 'json', params: { :sEcho=>"1", :iColumns=>"5", :sColumns=>"", 
			:iDisplayStart=>"0", :iDisplayLength=>"50", :mDataProp_0=>"id", 
			:mDataProp_1=>"Machine Name", :mDataProp_2=>"Used By", :mDataProp_3=>"Operating System",
			:mDataProp_4=>"Last sync", :sSearch=>"", :bRegex=>"false", :sSearch_0=>"", 
			:bRegex_0=>"false", :bSearchable_0=>"true", :sSearch_1=>"", :bRegex_1=>"false", 
			:bSearchable_1=>"true", :sSearch_2=>"", :bRegex_2=>"false", :bSearchable_2=>"true", 
			:sSearch_3=>"", :bRegex_3=>"false", :bSearchable_3=>"true", :sSearch_4=>"", 
			:bRegex_4=>"false", :bSearchable_4=>"true", :iSortCol_0=>"0", :sSortDir_0=>"asc", 
			:iSortingCols=>"1", :bSortable_0=>"false", :bSortable_1=>"true", :bSortable_2=>"true", 
			:bSortable_3=>"true", :bSortable_4=>"true", :scan_agent_filter=>"0" }

			expect(response).to be_successful
			assigns[:scan_agents].each do |c|
				response.body.should =~ /#{c["Machine Name"]["machine_name"]}/
			end
		end

		it "should fetch scan agents as JSON with active filter" do
			
			sc = @items.first
			sc.updated_at = 3.days.ago				
			sc.save
			post :filter_scan_agents, :format => 'json', params: { :sEcho=>"1", :iColumns=>"5", :sColumns=>"", 
			:iDisplayStart=>"0", :iDisplayLength=>"50", :mDataProp_0=>"id", 
			:mDataProp_1=>"Machine Name", :mDataProp_2=>"Used By", :mDataProp_3=>"Operating System",
			:mDataProp_4=>"Last sync", :sSearch=>"", :bRegex=>"false", :sSearch_0=>"", 
			:bRegex_0=>"false", :bSearchable_0=>"true", :sSearch_1=>"", :bRegex_1=>"false", 
			:bSearchable_1=>"true", :sSearch_2=>"", :bRegex_2=>"false", :bSearchable_2=>"true", 
			:sSearch_3=>"", :bRegex_3=>"false", :bSearchable_3=>"true", :sSearch_4=>"", 
			:bRegex_4=>"false", :bSearchable_4=>"true", :iSortCol_0=>"0", :sSortDir_0=>"asc", 
			:iSortingCols=>"1", :bSortable_0=>"false", :bSortable_1=>"true", :bSortable_2=>"true", 
			:bSortable_3=>"true", :bSortable_4=>"true", :scan_agent_filter=>"1" }

			expect(response).to be_successful
			assigns[:scan_agents].each do |c|
				response.body.should =~ /#{c["Machine Name"]["machine_name"]}/
			end
		end

		it "should fetch scan agents as JSON with inactive filter" do
			sc = @items.first
			sc.updated_at = 15.days.ago				
			sc.save
			post :filter_scan_agents, :format => 'json', params: { :sEcho=>"1", :iColumns=>"5", :sColumns=>"", 
			:iDisplayStart=>"0", :iDisplayLength=>"50", :mDataProp_0=>"id", 
			:mDataProp_1=>"Machine Name", :mDataProp_2=>"Used By", :mDataProp_3=>"Operating System",
			:mDataProp_4=>"Last sync", :sSearch=>"", :bRegex=>"false", :sSearch_0=>"", 
			:bRegex_0=>"false", :bSearchable_0=>"true", :sSearch_1=>"", :bRegex_1=>"false", 
			:bSearchable_1=>"true", :sSearch_2=>"", :bRegex_2=>"false", :bSearchable_2=>"true", 
			:sSearch_3=>"", :bRegex_3=>"false", :bSearchable_3=>"true", :sSearch_4=>"", 
			:bRegex_4=>"false", :bSearchable_4=>"true", :iSortCol_0=>"0", :sSortDir_0=>"asc", 
			:iSortingCols=>"1", :bSortable_0=>"false", :bSortable_1=>"true", :bSortable_2=>"true", 
			:bSortable_3=>"true", :bSortable_4=>"true", :scan_agent_filter=>"2" }

			expect(response).to be_successful
			assigns[:scan_agents].each do |c|
				response.body.should =~ /#{c["Machine Name"]["machine_name"]}/
			end
		end

	end

    describe '#registration_token' do
      it 'should return the registation_key when registration_token endpoint is triggered' do
        os_type = 'windows'
        key = @account.registration_key(:agent, os_type)
        get :registration_token, format: 'json', params: {os_type: os_type}
        response_key = JSON.parse(response.body)
        expect(response_key['key']).to eq(key)
      end
    end

	describe "#uninstall" do

		before_all do
			@account.scan_agents.reload.destroy_all
			@items = create_scan_agents(5)
		end

		it "should uninstall a scan agent" do
			sc = @items.first
			post :uninstall, :format => 'json', params: { :id => "#{sc.id}", :page => "1" }
			sc.reload.uninstalled.should be true
			expect(response).to be_successful
			response.body.should =~ /true/
		end

		it "should uninstall multiple scan agents" do
			sc_1 = @items[0]
			sc_2 = @items[1]
			post :uninstall, :format => 'json', params: { :ids => ["#{sc_1.id}","#{sc_2.id}"], :page => "1" }
			sc_1.reload.uninstalled.should be true
			sc_2.reload.uninstalled.should be true
			expect(response).to be_successful
			response.body.should =~ /true/
		end
	end

	describe "#agent_exist" do
		it "should return true/false based on the availability of agent for that account in S3 bucket" do
			os_type = "mac"
			manifest = JSON.parse(URI.open("http://fstools.freshasset.com/agent/#{os_type}-manifest.json").read)
			probe_version = (manifest["AvailableTo"] == "*" || manifest["AvailableTo"].include?(@account.full_domain.split(".").first)) ? manifest["ProductVersion"] : manifest["OldVersion"]

			expected_result = CloudAdapter::Storage.exists?("#{@account.id}/fs-mac-agent-#{probe_version}.tar.gz", "assets-discovery")
			get :agent_exist, params: { :os_type => os_type }

			expect(response).to be_successful
			JSON.parse(response.body)["exist"].should be_eql expected_result
		end

		it "should return error if invalid os_type is passed" do
			get :agent_exist, params: { :os_type => "invalid_os_type" }
			response.should be_discovery_response_with_success_and_error :success => false, :error => I18n.t('denied_operation')
		end
	end

	describe "#dload_agent" do
		# stubbing cdn_latest_agent_version method because cdn_manifest_content(agent_type) returns OlderVersion key instead of OldVersion Key
		it "should download the latest version of agent from S3" do
			allow_any_instance_of(Itil::ScanAgentsUiController).to receive(:cdn_latest_agent_version).and_return('4.2.0')
			Sidekiq::Testing.inline! do
			  get :dload_agent, params: { :os_type => "mac" }
			  expect(response).to be_successful
			  response.header["Content-Disposition"].should =~ /"fs-mac-agent-\d.\d.\d.tar.gz"/
      end
		end
	end

	describe "#start_dload" do
		it "should start download the agent through worker" do
			size_before_adding = Sidekiq::Queues.jobs_by_queue['realtime_high'].count
			get :start_dload, params: { :os_type => "mac" }
			expect(response).to be_successful
			JSON.parse(response.body)["success"].should be_eql true
			expect(Sidekiq::Queues.jobs_by_queue['realtime_high'].count).to eql(size_before_adding + 1)
		end

		it "should start download the mac agent through worker and worker should get executed with function error" do
			res = Aws::Lambda::Types::InvocationResponse.new()
			res.status_code = 200
			res.function_error = "error"
			res.payload = "no function error"
			allow_any_instance_of(CloudAdapter::Lambda).to receive(:invoke).and_return(res)
			Sidekiq::Testing.inline! do
				get :start_dload, params: { os_type: "mac" }
			end
		end

		it "should start download the mac agent through worker and worker should get executed without errors" do
			res = Aws::Lambda::Types::InvocationResponse.new()
			res.status_code = 200
			allow_any_instance_of(CloudAdapter::Lambda).to receive(:invoke).and_return(res)
			Sidekiq::Testing.inline! do
				get :start_dload, params: { os_type: "mac" }
			end
		end

		it "should start download the windows agent through worker and worker should get executed" do
			res = Aws::Lambda::Types::InvocationResponse.new()
			res.status_code = 200
			allow_any_instance_of(CloudAdapter::Lambda).to receive(:invoke).and_return(res)
			Sidekiq::Testing.inline! do
				get :start_dload, params: { os_type: "windows" }
				expect(response).to be_successful
			end
		end

    it 'should not invoke Lamba when os_type is windows' do
      allow(CloudAdapter::Storage).to receive(:read).and_return(true)
      allow(CloudAdapter::Storage).to receive(:store).and_return(true)
      expect(CloudAdapter::Lambda).not_to receive(:invoke)
      Sidekiq::Testing.inline! do
        get :start_dload, params: { os_type: 'windows' }
        response.should be_successful
      end
    end

    it 'should invoke Lamba when os_type is not windows' do
      allow_any_instance_of(CloudAdapter::Lambda).to receive(:invoke).and_return(true)
      expect(CloudAdapter::Lambda).to receive(:invoke)
      Sidekiq::Testing.inline! do
        get :start_dload, params: { os_type: 'mac' }
        response.should be_successful
      end
    end

		describe '#regenerate_registration_token' do

      it 'should regenerate registration token for windows agent' do
        registration_key_before_regeneration = @account.registration_key(:agent, 'windows')

        put :regenerate_registration_token, params: { os_type: 'windows' }

        @account.clear_account_additional_settings_from_cache
        response.should be_successful
        expect(JSON.parse(response.body)['success']).to be_truthy
        expect(@account.account_additional_settings.reload.additional_settings.key?(Cmdb::Discovery::Constants::REG_TOKEN_REGENERATED_EPOCH_KEYS_IN_ACCOUNT_ADDITIONAL_SETTINGS[:windows_agent])).to be_truthy
        updated_registration_key = @account.registration_key(:agent, 'windows')
        expect(updated_registration_key).not_to be_eql(registration_key_before_regeneration)
      end

      it 'should not regenerate registration token for windows agent if os_type is not passed' do
        registration_key_before_regeneration = @account.registration_key(:agent, 'windows')

        put :regenerate_registration_token

        @account.clear_account_additional_settings_from_cache
        response.should be_successful
        expect(JSON.parse(response.body)['success']).to be_falsey
        current_registration_key = @account.registration_key(:agent, 'windows')
        expect(current_registration_key).to be_eql(registration_key_before_regeneration)
      end

      %w('mac', 'linux').each do |os|
        it "should not regenerate registration token for #{os} agent" do
          registration_key_before_regeneration = @account.registration_key(:agent, os)

          put :regenerate_registration_token, params: { os_type: os }

          @account.clear_account_additional_settings_from_cache
          response.should be_successful
          expect(JSON.parse(response.body)['success']).to be_falsey
          current_registration_key = @account.registration_key(:agent, os)
          expect(current_registration_key).to be_eql(registration_key_before_regeneration)
        end
      end

		end

  end

  # ESM (Enterprise Service Management) Test Cases for index and filter_scan_agents
  context 'ESM - index and filter_scan_agents' do
    before_all do
      @search_term = 'test_agent'

      # Create workspaces
      @accessible_workspace = create_workspaces
      @another_accessible_workspace = create_workspaces
      @archived_workspace = create_workspaces({ state: Workspace::WORKSPACE_STATE[:archived] })

      # Create groups in different workspaces
      @accessible_workspace_group1 = create_group(@account, { workspace_id: @accessible_workspace.display_id })
      @accessible_workspace_group2 = create_group(@account, { workspace_id: @accessible_workspace.display_id })
      @another_accessible_workspace_group = create_group(@account, { workspace_id: @another_accessible_workspace.display_id })
      @archived_workspace_group = create_group(@account, { workspace_id: @archived_workspace.display_id })

      # Create ESM agents with different workspace access
      @esm_global_agent = add_test_esm_agent(@account, {
        workspace_info: [
          { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: @admin_role.id, role_type: Role::ROLE_TYPES[:admin] }] },
          { workspace_id: @accessible_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: @view_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], role_type: Role::ROLE_TYPES[:data] }] },
          { workspace_id: @another_accessible_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: @view_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], role_type: Role::ROLE_TYPES[:data] }] }
        ]
      })

      @esm_group_agent = add_test_esm_agent(@account, {
        workspace_info: [
          { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: @admin_role.id, role_type: Role::ROLE_TYPES[:admin] }] },
          { workspace_id: @accessible_workspace.display_id, observer_of: [], member_of: [@accessible_workspace_group1.id], roles: [{ role_id: @view_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'], role_type: Role::ROLE_TYPES[:data] }] }
        ]
      })

      @esm_limited_agent = add_test_esm_agent(@account, {
        workspace_info: [
          { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: @admin_role.id, role_type: Role::ROLE_TYPES[:admin] }] },
          { workspace_id: @accessible_workspace.display_id, observer_of: [], member_of: [@accessible_workspace_group1.id], roles: [{ role_id: @view_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: @accessible_workspace_group1.id, role_type: Role::ROLE_TYPES[:data] }] }
        ]
      })

      # Create scan agents in different workspaces and groups
      @account.config_items.reload.destroy_all
      @account.scan_agents.reload.destroy_all
      config_item_params = [
        { ci_type_id: @account.ci_types.laptop.id, name: @search_term, workspace_id: @accessible_workspace.display_id, group_id: @accessible_workspace_group1.id },
        { ci_type_id: @account.ci_types.laptop.id, workspace_id: @accessible_workspace.display_id, group_id: @accessible_workspace_group2.id },
        { ci_type_id: @account.ci_types.laptop.id, workspace_id: @another_accessible_workspace.display_id, group_id: @another_accessible_workspace_group.id },
        { ci_type_id: @account.ci_types.laptop.id, workspace_id: @archived_workspace.display_id, group_id: @archived_workspace_group.id }
      ]
      create_esm_test_scan_agents(config_item_params)
    end

    describe '#index - ESM' do
      context 'with global scope agent' do
        before do
          log_in(@esm_global_agent)
        end

        it 'should load index page with correct items_count for global scope' do
          get :index, format: :html
          expect(response).to be_successful
          expect(assigns[:items_count]).to eq(3) # Should see all scan agents
        end

        it 'should handle empty scan agents list' do
          @account.config_items.reload.destroy_all
          @account.scan_agents.reload.destroy_all
          get :index, format: :html
          expect(response).to be_successful
          expect(assigns[:items_count]).to eq(0)
        end
      end

      context 'with group scope agent' do
        before(:each) do
          log_in(@esm_group_agent)
        end

        it 'should only count scan agents visible to group scope' do
          get :index, format: :html
          expect(response).to be_successful
          expect(assigns[:items_count]).to eq(1) # Should only see agents in same group
        end

        it 'should show zero count when agent has no group' do
          @esm_group_agent.agent.update(group_ids: [])
          get :index, format: :html
          expect(response).to be_successful
          expect(assigns[:items_count]).to eq(0)
        end
      end

      context 'with limited workspace access' do
        before(:each) do
          log_in(@esm_limited_agent)
        end

        it 'should only count scan agents from specific groups' do
          get :index, format: :html
          expect(response).to be_successful
          expect(assigns[:items_count]).to eq(1)
        end
      end
    end

    describe '#filter_scan_agents - ESM' do
      context 'with global scope agent' do
        before do
          log_in(@esm_global_agent)
        end

        it 'should return all accessible scan agents as JSON' do
          post :filter_scan_agents, format: :json, params: {
            sEcho: '1', iColumns: '5', sColumns: '',
            iDisplayStart: '0', iDisplayLength: '50',
            sSearch: '', bRegex: 'false',
            scan_agent_filter: '0'
          }

          expect(response).to be_successful
          expect(response.content_type).to match(%r{application/json})
          json_response = JSON.parse(response.body)
          validate_scan_agents_response(json_response, @esm_global_agent)
        end

        it 'should handle search functionality correctly' do
          search_asset = @account.config_items.permissible(@esm_global_agent).find_by(name: @search_term)
          mock_search_service_response([search_asset.id])
          post :filter_scan_agents, format: :json, params: {
            sEcho: '2', iColumns: '5', sColumns: '',
            iDisplayStart: '0', iDisplayLength: '50',
            sSearch: @search_term, bRegex: 'false',
            scan_agent_filter: '0'
          }

          expect(response).to be_successful
          json_response = JSON.parse(response.body)
          validate_scan_agents_response(json_response, @esm_global_agent, [search_asset.name])
        end

        it 'should handle pagination parameters' do
          post :filter_scan_agents, format: :json, params: {
            sEcho: '1', iColumns: '5', sColumns: '',
            iDisplayStart: '1', iDisplayLength: '2',
            sSearch: '', bRegex: 'false',
            scan_agent_filter: '0'
          }

          expect(response).to be_successful
          json_response = JSON.parse(response.body)
          expect(json_response['aaData'].length).to be <= 2
        end

        it 'should handle different scan_agent_filter values' do
          # Test with active filter (filter = 1)
          post :filter_scan_agents, format: :json, params: {
            sEcho: '1', iColumns: '5', sColumns: '',
            iDisplayStart: '0', iDisplayLength: '50',
            sSearch: '', bRegex: 'false',
            scan_agent_filter: '1'
          }

          expect(response).to be_successful
          json_response = JSON.parse(response.body)
          validate_scan_agents_response(json_response, @esm_global_agent)
        end
      end

      context 'with group scope agent' do
        before do
          log_in(@esm_group_agent)
        end

        it 'should only return scan agents from agent\'s group' do
          post :filter_scan_agents, format: :json, params: {
            sEcho: '1', iColumns: '5', sColumns: '',
            iDisplayStart: '0', iDisplayLength: '50',
            sSearch: '', bRegex: 'false',
            scan_agent_filter: '0'
          }

          expect(response).to be_successful
          json_response = JSON.parse(response.body)
          validate_scan_agents_response(json_response, @esm_group_agent)
        end

        it 'should return empty results when agent has no group' do
          @esm_group_agent.agent.update(group_ids: [])
          post :filter_scan_agents, format: :json, params: {
            sEcho: '1', iColumns: '5', sColumns: '',
            iDisplayStart: '0', iDisplayLength: '50',
            sSearch: '', bRegex: 'false',
            scan_agent_filter: '0'
          }

          expect(response).to be_successful
          json_response = JSON.parse(response.body)
          expect(json_response['iTotalRecords']).to eq(0)
          expect(json_response['aaData']).to eq([])
        end

        it 'should handle search within group scope' do
          search_asset = @account.config_items.permissible(@esm_group_agent).find_by(name: @search_term)
          mock_search_service_response([search_asset.id])
          post :filter_scan_agents, format: :json, params: {
            sEcho: '1', iColumns: '5', sColumns: '',
            iDisplayStart: '0', iDisplayLength: '50',
            sSearch: @search_term, bRegex: 'false',
            scan_agent_filter: '0'
          }

          expect(response).to be_successful
          json_response = JSON.parse(response.body)
          # Should only search within accessible group agents
          validate_scan_agents_response(json_response, @esm_group_agent, [search_asset.name])
        end
      end

      context 'with limited workspace access' do
        before do
          log_in(@esm_limited_agent)
        end

        it 'should return scan agents from specific groups' do
          post :filter_scan_agents, format: :json, params: {
            sEcho: '1', iColumns: '5', sColumns: '',
            iDisplayStart: '0', iDisplayLength: '50',
            sSearch: '', bRegex: 'false',
            scan_agent_filter: '0'
          }

          expect(response).to be_successful
          json_response = JSON.parse(response.body)
          validate_scan_agents_response(json_response, @esm_limited_agent)
        end
      end
    end
  end
end
