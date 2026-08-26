# frozen_string_literal: true
require 'spec_helper'
module Ember
  RSpec.describe BootstrapController, type: :controller, v2_controller: true do
    include Ember::BootstrapHelper
    include ControllerCachingHelper
    include(::WorkspacesHelper)
    include ClientHelper
    before do
      stub_private_api
      setup
    end
    after do
      stub_public_api
    end
    it "cached response for invalid entity key agents groups" do
      allow(controller).to receive(:cached_entity_map).and_return(agents_groups: Faker::Lorem.word)
      expect { get(:agents_groups, controller_params) }.to raise_error(ArgumentError, /Invalid ENTITY_API_KEY/)
    end
    it "for invalid entity key agents groups" do
      allow(controller).to receive(:etag_entity_map).and_return(agents_groups: Faker::Lorem.word)
      expect { get(:agents_groups, controller_params) }.to raise_error(ArgumentError, /Invalid ENTITY_API_KEY/)
    end
    it "index" do
      get(:index, controller_params)
      assert_response(200)
      expect(JSON.parse(response.body).keys).to(eq(["csrf_token"]))
    end
    it "account" do
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      get(:account, controller_params)
      assert_response(200)
      results = JSON.parse(response.body)
      expect(results.key?("bootstrap")).to(eq(true))
      expected_keys = %w[id full_domain helpdesk_name name time_zone language product date_format time_format currency_symbol supported_languages custom_translations sandbox_account marketplace projects_under_migration public_url_restricted collaboration_enabled is_freshid_v2_account portal subscription installed_apps force_authn_for_public_url features temp_features]
      expect((expected_keys - results["bootstrap"].keys)).to(be_empty)
    end

    it 'account for list auto refresh delay with default value' do
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      BaseRedis.remove_key(Redis::RedisKeys::LIST_PAGE_AUTO_REFRESH_DELAY)
      MemoizeUntil.clear_now_for(:day, :list_auto_refresh_delay)
      get(:account, params: controller_params[:params])
      assert_response(200)
      results = JSON.parse(response.body)
      expect(results['bootstrap']['list_auto_refresh_delay']).to(eq(7000))
    end

    it 'account for list auto refresh delay with dynamic value' do
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      BaseRedis.set_key(Redis::RedisKeys::LIST_PAGE_AUTO_REFRESH_DELAY, 3000)
      MemoizeUntil.clear_now_for(:day, :list_auto_refresh_delay)
      get(:account, params: controller_params[:params])
      assert_response(200)
      results = JSON.parse(response.body)
      expect(results['bootstrap']['list_auto_refresh_delay']).to(eq(3000))
    end

    it "account with esm" do
      begin
        (
        allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
        get(:account, controller_params)
        assert_response(200)
        results = JSON.parse(response.body)
        expect(results.key?("bootstrap")).to(eq(true))
        expected_keys = %w[id full_domain helpdesk_name name time_zone language product date_format time_format currency_symbol supported_languages custom_translations sandbox_account marketplace projects_under_migration public_url_restricted collaboration_enabled is_freshid_v2_account portal subscription installed_apps force_authn_for_public_url features temp_features]
        expect((expected_keys - results["bootstrap"].keys)).to(be_empty))
      ensure

      end
    end

    context 'when workspace setup pending in ESM SKU accounts' do
      before do
        ::Subscription::CloudTypes.set_current_as(:esm)
        allow(Account).to receive(:current).and_return(@account)
        allow(@account).to receive(:account_additional_settings_from_cache).and_call_original
        allow(@account).to receive_message_chain(:account_additional_settings_from_cache, :additional_settings).and_return({})
        global_ws_only_list = @account.workspaces.where(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
        allow(@account).to receive(:workspaces_from_cache).and_return(global_ws_only_list)
      end

      it 'redirects to department selection page by default' do
        allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
        get(:version, params: controller_params[:params])
        redirection_url = "http://#{Account.current.full_domain}#{::Admin::GettingStartedHelper::GET_STARTED_URL}"
        assert_response(302)
        expect(response.location).to(eq(redirection_url))
      end

      it 'renders response for whitelisted endpoints' do
        allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
        expect(::Admin::GettingStartedHelper::WS_SIGNUP_WHITELISTED_PATHS).to include("#{::API_V2_PATH}/bootstrap/account")
        get(:account, params: controller_params[:params])
        assert_response(200)
        results = JSON.parse(response.body)
        expect(results.key?('bootstrap')).to(eq(true))
        expected_keys = %w[id full_domain helpdesk_name name time_zone language product date_format time_format currency_symbol supported_languages custom_translations sandbox_account marketplace projects_under_migration public_url_restricted collaboration_enabled is_freshid_v2_account portal subscription installed_apps force_authn_for_public_url features temp_features]
        expect((expected_keys - results['bootstrap'].keys)).to(be_empty)
      end
    end

    it "account with box as installed application" do
      begin
        installed_app = Integrations::Application.find_by(name: 'box').installed_applications.build(configs: ({ inputs: ({}) }))
        installed_app.save(validate: false)
        allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
        get(:account, controller_params)
        assert_response(200)
        results = JSON.parse(response.body)
        expect(results.key?("bootstrap")).to(eq(true))
        expect(results['bootstrap']['installed_apps']['box']).to(be_nil)
      ensure
        installed_app.delete
      end
    end
    it "account with dropbox as installed application" do
      begin
        configs = { inputs: ({ 'app_key' => Faker::Name.name }) }
        application = Integrations::Application.find_by(name: 'dropbox')
        Integrations::InstalledApplication.upsert_all([{
          account_id: @account.id,
          application_id: application.id,
          configs: configs,
          created_at: Time.current,
          updated_at: Time.current
        }])
        installed_app = @account.installed_applications.find_by(application_id: application.id)
        allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
        get(:account, controller_params)
        assert_response(200)
        results = JSON.parse(response.body)
        expect(results['bootstrap']['installed_apps']['dropbox']).to(eq(configs[:inputs]['app_key']))
      ensure
        installed_app&.delete
      end
    end
    it "account with google drive as installed application" do
      begin
        configs = { inputs: ({ 'app_key' => Faker::Name.name }) }
        application = Integrations::Application.find_by(name: 'google_drive')
        Integrations::InstalledApplication.upsert_all([{
          account_id: @account.id,
          application_id: application.id,
          configs: configs,
          created_at: Time.current,
          updated_at: Time.current
        }])
        installed_app = @account.installed_applications.find_by(application_id: application.id)
        allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
        get(:account, controller_params)
        assert_response(200)
        results = JSON.parse(response.body)
        expect(results['bootstrap']['installed_apps']['google_drive']).to(eq(configs[:inputs]))
      ensure
        installed_app&.delete
      end
    end
    it "account with freshrelease as installed application" do
      begin
        configs = { inputs: ({ 'app_key' => Faker::Name.name }) }
        installed_app = Integrations::Application.find_by(name: "freshrelease").installed_applications.build(configs: configs)
        installed_app.save(validate: false)
        allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
        get(:account, controller_params)
        assert_response(200)
        results = JSON.parse(response.body)
        expect(results['bootstrap']['installed_apps']['freshrelease']).to(eq(configs[:inputs]))
      ensure
        installed_app.delete
      end
    end
    it "agents groups" do
      get(:agents_groups, controller_params)
      assert_response(200)
      match_json(agents_groups_pattern(fetch_agents, @account.groups.includes(:agent_groups)))
    end
    it "agents groups with oncall feature" do
      begin
        (@account.features.oncall_scheduling.create
        get(:agents_groups, controller_params)
        assert_response(200)
        match_json(agents_groups_pattern(fetch_agents, @account.groups.includes(:agent_groups))))
      ensure
        @account.features.oncall_scheduling.destroy
      end
    end
    it "agents groups esm" do
      begin
        (
        DataVersion::Account.set(account_id: @account.id, entity: AgentGroup.name)
        get(:agents_groups, controller_params)
        assert_response(200))
      ensure

      end
    end
    it "agents groups invokes respond with etag and respond from cache" do
      allow(controller).to receive(:respond_with_etag).and_call_original
      allow(controller).to receive(:respond_from_cache).and_call_original

      get(:agents_groups, controller_params)

      expect(controller).to have_received(:respond_with_etag).once
      expect(controller).to have_received(:respond_from_cache).once
      assert_response(200)
      stub_public_api
    end
    it "agents groups caching response body on accessing private api" do
      request.path = "/api/_/bootstrap/agents_groups"
      DataVersion::Account.set(account_id: @account.id, entity: AgentGroup.name)
      get(:agents_groups, controller_params)
      assert_response(200)
    end
    it "agents groups respond from cache on accessing private api" do
      request.path = "/api/_/bootstrap/agents_groups"
      DataVersion::Account.set(account_id: @account.id, entity: AgentGroup.name)
      get(:agents_groups, controller_params)
      controller.instance_variable_set(:@_cached_response_key, nil)
      controller.instance_variable_set(:@_cached_response_data, nil)
    end
    it "agents groups respond from cache on accessing private api with right etag" do
      request.path = "/api/_/bootstrap/agents_groups"
      DataVersion::Account.set(account_id: @account.id, entity: AgentGroup.name)
      get(:agents_groups, controller_params)
      controller.instance_variable_set(:@_cached_response_key, nil)
      controller.instance_variable_set(:@_cached_response_data, nil)
      controller.instance_variable_set(:@_entity_etag, nil)
      get(:agents_groups, controller_params)
      expect(@response.headers["ETag"]).to(eq(DataVersion::Account.etag_for(account_id: @account.id, entity: AgentGroup.name)))
    end
    it "etag for agents groups" do
      get(:agents_groups, controller_params)
      assert_response(200)
      expect(@response.headers["ETag"]).to(eq(DataVersion::Account.etag_for(account_id: @account.id, entity: AgentGroup.name)))
    end
    it "304 for etag match agents groups" do
      request.headers["If-None-Match"] = DataVersion::Account.etag_for(account_id: @account.id, entity: controller.etag_entity_map[:agents_groups])
      get(:agents_groups, controller_params)
      assert_response(304)
      expect(@response.headers["ETag"]).to(eq(DataVersion::Account.etag_for(account_id: @account.id, entity: AgentGroup.name)))
    end
    it "200 for etag mismatch agents groups" do
      request.headers["If-None-Match"] = Faker::Lorem.characters(number: 15)
      get(:agents_groups, controller_params)
      assert_response(200)
      expect(@response.headers["ETag"]).to(eq(DataVersion::Account.etag_for(account_id: @account.id, entity: AgentGroup.name)))
    end
    it "me" do
      get(:me, controller_params)
      assert_response(200)
    end
    it "me with requester with pm access" do
      begin
        (allow_any_instance_of(User).to receive(:requester_with_pm_access?).and_return(true)
        get(:me, controller_params)
        assert_response(200)
        results = JSON.parse(response.body)["agent"]
        expect(results["privileged_groups"]).to(be_empty)
        expect(results["groups"]).to(be_empty)
        expect(results["scopes"]).to(be_empty)
        expect(results["unaccessible_secret_groups"]).to(be_empty)
        expect(results["groups_with_manage_ticket_privilege"]).to(be_empty))
      ensure

      end
    end

    it 'should return the groups_with_manage_ticket_privilege with the groups which the user is part of even though the user has all the privileges' do
      get(:me, params: controller_params[:params])
      assert_response(200)
      results = JSON.parse(response.body)['agent']
      expect(results['groups_with_manage_ticket_privilege']).not_to(be_empty)
      expect(results['groups_with_manage_ticket_privilege']).to include(@group.id)
    end

    it "version" do
      get(:version, controller_params)
      assert_response(200)
      expect(parse_response(response.body)).to(be_nil)
    end
    it "me yir video url when user has privilege" do
      video_url = "www.google.com"
      BaseRedis.add_to_hash(Redis::RedisKeys.key(:year_in_review, @account.id), "url", video_url)
      get(:me, controller_params)
      assert_response(200)
      expect(video_url).to(eq(JSON.parse(response.body)["agent"]["yir_video_url"]))
    end
    it "me yir video url when user has no privilege" do
      begin
        (video_url = "www.google.com"
        BaseRedis.add_to_hash(Redis::RedisKeys.key(:year_in_review, @account.id), "url", video_url)
        allow_any_instance_of(User).to receive(:can_view_all_tickets?).and_return(false)
        get(:me, controller_params)
        assert_response(200)
        expect(JSON.parse(response.body)["agent"]["yir_video_url"]).to(be_nil))
      ensure

      end
    end
    it "me yir video url when video url is not set" do
      BaseRedis.remove_key(Redis::RedisKeys.key(:year_in_review, @account.id))
      get(:me, controller_params)
      assert_response(200)
      expect(JSON.parse(response.body)["agent"]["yir_video_url"]).to(be_nil)
    end
    it "should return show nps survey false" do
      begin
        (allow_any_instance_of(User).to receive(:created_at).and_return(DateTime.now.days_ago(121))
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        get(:me, controller_params)
        assert_response(200)
        expect(JSON.parse(response.body)["agent"]["show_nps_survey"]).to(eq(false)))
      ensure

      end
    end
    it "when show nps survey true" do
      begin
        (allow_any_instance_of(Ember::BootstrapController).to receive(:show_nps_survey?).and_return(true)
        get(:me, controller_params)
        assert_response(200)
        user_role = current_user.roles.map(&:name)
        expect(JSON.parse(response.body)["agent"]["roles"]).to(eq(user_role)))
      ensure

      end
    end
    it "show nps survey id presence" do
      begin
        (allow_any_instance_of(Ember::BootstrapController).to receive(:show_nps_survey?).and_return(true)
        get(:me, controller_params)
        assert_response(200)
        expect(JSON.parse(response.body)["agent"]["survey_id"]).to(eq(AppConfig[:freshsurvey]["survey_id"]))
        expect(JSON.parse(response.body)["agent"]["survey_collector_id"]).to(eq(AppConfig[:freshsurvey]["survey_collector_id"])))
      ensure

      end
    end
    it "when whitelist extension feature" do
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      get(:account, controller_params)
      assert_response(200)
      results = JSON.parse(response.body)
      expect(results["bootstrap"].key?("attachment_extension_config")).to(eq(true))
      expect([]).to(eq(results["bootstrap"]["attachment_extension_config"]["extensions"]))
      expect(false).to(eq(results['bootstrap']['attachment_extension_config']['allow_empty_extension']))
    end
    it "when whitelist extension configured" do
      begin
        allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
        Config.whitelisted_attachment_extensions = { whitelisted_attachment_extensions: ([".pdf"]), allow_empty_extension: true }
        get(:account, controller_params)
        assert_response(200)
        results = JSON.parse(response.body)
        expect(results["bootstrap"].key?("attachment_extension_config")).to(eq(true))
        expect([".pdf"]).to(eq(results["bootstrap"]["attachment_extension_config"]["extensions"].reject{|r| r.length.zero?}))
        expect(true).to(eq(results['bootstrap']['attachment_extension_config']['allow_empty_extension']))
      ensure
        (
          Config.clear_cache_for(:whitelisted_attachment_extensions)
          Config.destroy_whitelisted_attachment_extensions!
        )
      end
    end

    describe '#business_objects' do

      it 'returns business objects with id_field: true in the expected format' do
        dummy_bo = create_dummy_business_object(id:1, title: 'Invoice', workspace_id: 1)
        dummy_bo1 = create_dummy_business_object(id:1, title: 'Contract', workspace_id: 2)
        dummy_bo2 = create_dummy_business_object(id:1, title: 'Hotel', workspace_id: 2, id_field: false)

        begin
          get :business_objects, params: controller_params[:params]
          assert_response(200)
          results = JSON.parse(response.body)
          expect(results['business_objects']).to match_array([
                                                               { 'id' => dummy_bo.id, 'title' => dummy_bo.title },
                                                               { 'id' => dummy_bo1.id, 'title' => dummy_bo1.title }
                                                             ])
        ensure
          dummy_bo.delete
          dummy_bo1.delete
          dummy_bo2.delete
        end
      end

      it 'returns an empty array if there are no id_field objects' do
        dummy_bo = create_dummy_business_object(id:1, title: 'Hotel', workspace_id: 2, id_field: false)

        begin
          get :business_objects, params: controller_params[:params]

          assert_response(200)
          parsed = JSON.parse(response.body)

          expect(parsed['business_objects']).to eq([])
        ensure
          dummy_bo.delete
        end

      end
    end

    describe 'when account is in msp mode', account_mode: :msp do
      context '#agents groups' do
        let(:client1) { create_client }
        let(:agent_role) { create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_tickets], role_type: Role::ROLE_TYPES[:data]) }
        let!(:agent1) { add_test_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, workspace_id: client1.display_id }] }) }

        context 'when msp_client_acl flag is disabled' do
          it 'returns all workspaces for agents' do
            get :agents_groups, params: controller_params[:params]
            assert_response(:ok)
            agent = parsed_response['agents'].detect { |a| a['id'] == agent1.id }
            expected_ws_ids = @account.workspaces_from_cache_by_display_ids.keys
            expect(agent['workspace_ids']).to match_array(expected_ws_ids)
          end
        end

        context 'when msp_client_acl flag is enabled' do
          before do
            allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
          end

          context 'when agent has specific client access' do
            it 'returns only permissible workspaces for agents' do
              get :agents_groups, params: controller_params[:params]
              assert_response(:ok)
              agent = parsed_response['agents'].detect { |a| a['id'] == agent1.id }
              expect(agent['workspace_ids']).to match_array([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, client1.display_id])
            end
          end

          context 'when agent has access to all clients' do
            let!(:agent2) { add_test_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }] }) }

            it 'returns all workspaces for that agent' do
              get :agents_groups, params: controller_params[:params]
              assert_response(:ok)
              agent = parsed_response['agents'].detect { |a| a['id'] == agent2.id }
              expected_ws_ids = @account.workspaces_from_cache_by_display_ids.keys
              expect(agent['workspace_ids']).to match_array(expected_ws_ids)
            end
          end
        end
      end
    end

    private

    def fetch_agents
      @account.all_users.includes(agent_groups: :group).technicians.order_by_name
    end

    def create_dummy_business_object(attrs = {})
      account = Account.current
      user_id = account.users.first.id

      account.business_objects.new.tap do |bo|
        bo.lego_entity_id = attrs[:id]
        bo.title = attrs[:title]
        bo.id_field = attrs.fetch(:id_field, true)
        bo.last_updated_user_id = user_id
        bo.workspace_id = attrs[:workspace_id] || 1
        bo.save
      end
    end
  end
end
