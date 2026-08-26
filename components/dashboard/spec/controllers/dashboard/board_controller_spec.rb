# frozen_string_literal: true
require_relative '../../spec_helper'
require_relative("../../../../../spec/support/itil/approval_helper")
require_relative("../../../../../spec/support/itil/change_helper")
require Rails.root.join('components/task/spec/helpers/task/task_filters_test_helper_methods.rb')

module Dashboard
  RSpec.describe BoardController, type: :controller, v2_controller: true do
    routes { Dashboard::Engine.routes }
    include(Dashboard::Constants)
    include(QueryHashHelper)
    include(Redis::RedisKeys)
    include(Redis::SortedSetRedis)
    include(::ControllerTestHelper)
    include(Dashboard::ErrorHelper)
    include(Itil::ApprovalHelper)
    include(Itil::ChangeHelper)
    include(GroupHelper)
    include(Itil::OthersRedis)
    include(Catalog::ItemHelper)
    include WorkspaceHelper
    include(BoardTestHelper)
    include(TicketFiltersTestHelper)
    include Task::TaskFiltersTestHelperMethods
    include ClientHelper
    before do
      setup
      @agent.make_current
      common_setup
    end
    @@before_all = false

    def common_setup
      return if @@before_all
      @account.add_feature(:custom_dashboard)
      @account.features.team_dashboard.create
      @account.dashboards.destroy_all
      @agent.groups << create_group(@account)
      create_widget_based_dashboards
      create_shared_dashboards
      @@before_all = true
      set_response_schema
    end
    def create_widget_based_dashboards
      @@scorecard_dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["scorecard"], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: rand(10) }, { module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: rand(10) }])
      @@leaderboard_dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["leaderboard"], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], filter_id: nil }])
      @@achievement_dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["achievement"], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], filter_id: nil }])
      @@approval_dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["approval"], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], filter_id: nil }])
      @@onb_scorecard_dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:onboarding], filter_id: 'all' }])
      @@ofb_scorecard_dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:offboarding], filter_id: 'all' }])
    end
    def set_response_schema
      @@response_schema = { "type" => "object", "required" => ([:widgets]), "properties" => ({ "widgets" => ({ "type" => "array", "items" => ({ "type" => "object", "properties" => ({ "id" => ({ "type" => "integer" }), "type" => ({ "type" => "integer" }), "module_type" => ({ "type" => "integer" }), "name" => ({ "type" => "string" }), "config_data" => ({ "type" => "object" }), "x" => ({ "type" => "integer" }), "y" => ({ "type" => "integer" }), "height" => ({ "type" => "integer" }), "width" => ({ "type" => "integer" }) }) }) }) }) }
    end
    def dashboard_list
      @@dashboard_list ||= []
    end
    def update_dashboard_list(dashboard_object)
      (dashboard_list << dashboard_object)
    end
    def create_shared_dashboards
      @@leaderboard_shared_dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["leaderboard"], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other] }], Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
      @@scorecard_shared_dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["scorecard"], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: rand(10) }, { module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: rand(10) }], Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents])
    end

    it("widget data preview for agent availability 200") do
      @account.features.round_robin.create
      create_group(@account, { ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:round_robin] })
      get(:widget_data_preview, controller_params(version: "private", type: "agent_availability", module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other]))
      assert_response(200)
    end

    it('fetch filter data for barchart should fallback to db if search service is down and category is workspace_id') do
      category_type = 'workspace_id'
      allow(Dashboard::Widgets::SearchServiceTrendCount).to(receive(:new).and_raise(SearchService::Errors::RequestTimedOutException))
      get(:fetch_filter_data, controller_params(version: 'private', type: 'barchart', filter_id: 'all_tickets', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], category: category_type))
      assert_response(200)
      expect(JSON.parse(response.body)['preview_data']['category_type']).to(eq(category_type))
    end

    it('fetch filter data for barchart should fallback to db if search service is down') do
      allow(Dashboard::Widgets::SearchServiceTrendCount).to(receive(:new).and_raise(SearchService::Errors::RequestTimedOutException))
      allow(Workspace).to(receive(:single_workspace_mode).and_return(false))
      get(:fetch_filter_data, controller_params(version: 'private', type: 'barchart', filter_id: 'all_tickets', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], category: 'agents'))
      assert_response(200)
    end

    it('fetch filter data for barchart in single workspace mode should fallback to db if search service is down') do
      allow(Dashboard::Widgets::SearchServiceTrendCount).to(receive(:new).and_raise(SearchService::Errors::RequestTimedOutException))
      allow(Workspace).to(receive(:single_workspace_mode).and_return(true))
      get(:fetch_filter_data, controller_params(version: 'private', type: 'barchart', filter_id: 'all_tickets', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], category: 'agents'))
      assert_response(200)
    end
    it("fetch filter data for leaderboard 401") do
      begin
        allow_any_instance_of(Account).to receive(:has_features?).with([:gamification, :gamification_enable]).and_return(false)
        expect_any_instance_of(Account).to receive(:has_features?).with([:gamification, :gamification_enable]).at_most(:twice)
        @account.features.gamification.destroy!
        get(:fetch_filter_data, controller_params(version: "private", type: "leaderboard"))
        assert_response(401)
      ensure

      end
    end
    it("widgets data for agent availability widget for shared dashboard 200") do
      @@agent_availability_shared_dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['agent_availability'], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], group: @account.groups.first.id }], Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
      @account.features.round_robin.create
      @account.groups.first.update(ticket_assign_type: true)
      allow_any_instance_of(User).to(receive(:privilege?).with(:manage_agent_availability).and_return(false))
      allow_any_instance_of(User).to(receive(:privilege?).with(:helpdesk_actions, nil, {options: {account_level_access: false, workspace_id: nil}}).and_return(true))
      allow_any_instance_of(User).to(receive(:privilege?).with(:manage_agents, nil, { options: {}}).and_return(false))
      allow_any_instance_of(User).to(receive(:privilege?).with(:manage_agents).and_return(false))
      get(:widgets_data, controller_params(version: 'private', type: 'agent_availability', id: @@agent_availability_shared_dashboard.db_record.id, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]))
      assert_response(200)
    end
    it("widgets data for approval widget 200") do
      create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["approval"], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], filter_id: nil }])
      service_request = create_service_request
      create_approval(approvable: service_request, approvable_type: "Helpdesk::Ticket", member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      create_approval(member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      get(:widgets_data, controller_params(version: "private", type: "approval"))
      assert_response(200)
      expect(Itil::Approval.itil_approvals(@agent.id).requested_approvals.count).to(eq(JSON.parse(response.body)["widgets"].first["widget_data"]["count"]))
      @account.dashboards.destroy_all
    end
    it("approval widgets data when itil unavailable") do
      create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["approval"], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], filter_id: nil }])
      set_others_sorted_key(Itil::RedisKeys::ITIL_MODULES_DATA_DROP, Date.today.to_time.to_i, @account.id)
      create_approval(approvable: create_service_request, approvable_type: "Helpdesk::Ticket", member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      create_approval(member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      get(:widgets_data, controller_params(version: "private", type: "approval"))
      assert_response(200)
      expect(Itil::Approval.ticket_approvals(@agent.id).requested_approvals.count).to(eq(JSON.parse(response.body)["widgets"].first["widget_data"]["count"]))
      expect((JSON.parse(response.body)["widgets"].first["widget_data"]["count"] != Itil::Approval.itil_approvals(@agent.id).requested_approvals.count)).to(be_truthy)
      remove_others_sorted_key(Itil::RedisKeys::ITIL_MODULES_DATA_DROP, @account.id)
      @account.dashboards.destroy_all
    end
    # @todo: Split into old and new priv checks
    it('widgets data for freshvisual widgets without manage_agents privilege') do
      begin
        @account.features.team_dashboard.destroy!
        @account.dashboards.destroy_all
        group = create_group(@account, name: "Team Dashboard Group")
        filter_id = set_filter_visibility(@account, @agent, Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], group.id)
        fv_dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["avg_resolution"], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], type: Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["avg_resolution"], filter_id: filter_id }], Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
        allow_any_instance_of(User).to(receive(:privilege?).with(:manage_agents).and_return(true))
        allow_any_instance_of(User).to(receive(:privilege?).with(:helpdesk_actions, nil, options: {account_level_access: false, workspace_id: nil}).and_return(true))
        get(:widgets_data, controller_params(id: fv_dashboard.db_record.id, version: "private", type: "freshvisual", visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]))
        res = JSON.parse(response.body)
        expect(res["widgets"][0]["widget_data"]["error"]).to(eq("widget_error"))
        Dashboard::Board.find_by(id: fv_dashboard.db_record.id).destroy
      ensure
        group.destroy
        @account.features.team_dashboard.destroy!
        @account.dashboards.destroy_all
      end
    end
    it("shared dashboard update with group visibility 200") do
      begin
        @account.features.team_dashboard.create
        create_shared_dashboards
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        item = @agent.agent.shared_dashboards.first
        updated_atributes = { "name" => "edit_dashboard", "visibility" => ({ "visibility" => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], "group_id" => @agent.agent_groups.first.group_id }), :loaded_at => item.updated_at.to_i }
        put(:update, controller_params(wrap_cname(updated_atributes).merge(version: "private", id: item.id), false))
        assert_response(200)
        response_hash = JSON.parse(response.body)
        expect(response_hash).to match_json_expression(Dashboard::BoardBlueprint.render_as_json(@agent.agent.shared_dashboards.first, view: :dashboard_details, root: :dashboard))
      ensure
        @account.features.team_dashboard.destroy!
      end
    end
    it("shared dashboard update with myself visibility 200") do
      begin
        @account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        create_shared_dashboards
        item = @agent.agent.shared_dashboards.first
        updated_atributes = { "name" => "edit_dashboard", "visibility" => ({ "visibility" => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }), :loaded_at => item.updated_at.to_i }
        put(:update, controller_params(wrap_cname(updated_atributes).merge(version: "private", id: item.id), false))
        assert_response(200)
        response_hash = JSON.parse(response.body)
        expect(response_hash).to match_json_expression(Dashboard::BoardBlueprint.render_as_json(@agent.agent.shared_dashboards.first, view: :dashboard_details, root: :dashboard))
      ensure
        @account.features.team_dashboard.destroy!
        @account.dashboards.destroy_all
      end
    end
    it("shared dashboard ownership change along with visibility to group") do
      begin
        @account.features.team_dashboard.create
        allow(Workspace).to receive(:single_workspace_mode).and_return(true)
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        group = create_group(@account, {name: 'Team Dashboard Group'})
        user = add_agent(@account, {group_id: group.id})
        login_as(user)
        create_shared_dashboards
        dashboard = @agent.agent.shared_dashboards.detect do |dashboard|
          (dashboard.accessible.visibility == 1)
        end
        updated_atributes = { "name" => "edit_dashboard", "visibility" => ({ "visibility" => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], "group_id" => group.id }), :loaded_at => dashboard.updated_at.to_i }
        put(:update, controller_params(wrap_cname(updated_atributes).merge(version: "private", id: dashboard.id), false))
        @response_hash = JSON.parse(response.body).deep_symbolize_keys
        dashboard = Dashboard::Board.find_by(id: @response_hash[:dashboard][:id])
        assert_response(200)
        expect((dashboard.user_id == user.id)).to(be_truthy)
      ensure
        @account.features.team_dashboard.destroy!
        User.reset_current
      end
    end
    it('widgets data for workspace specific filter') do
      it_workspace_filter = current_account.safe_send('ticket_filters').my_ticket_filters(current_user).detect { |w| w.workspace_id == 2 }
      dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['barchart'], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: it_workspace_filter.id, category: 'agent' }], Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
      allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
      get(:widgets_data, controller_params(id: dashboard.db_record.id, version: 'private', type: 'es_widget', visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]))
      assert_response(200)
    end
    it("shared dashboard ownership change when limit exceeded 400") do
      begin
        @account.features.team_dashboard.create
        @account.dashboards.destroy_all
        user = add_test_agent(@account, role: Role.find_by(name: 'Account Admin').id)
        login_as(user)
        create_shared_dashboards
        dashboard = @agent.agent.shared_dashboards.detect do |dashboard|
          (dashboard.accessible.visibility == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
        end
        20.times do
          create_dashboard_with_widgets(user, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["scorecard"], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: rand(10) }, { module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: rand(10) }], Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me])
        end
        updated_atributes = { "name" => "edit_dashboard", "visibility" => ({ "visibility" => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }), :loaded_at => dashboard.updated_at.to_i }
        put(:update, controller_params(wrap_cname(updated_atributes).merge(version: "private", id: dashboard.id), false))
        @response_hash = JSON.parse(response.body).deep_symbolize_keys
        assert_response(400)
        expect(@response_hash[:errors].first[:field].eql?('max_dashboard_reached')).to(eq(true))
      ensure
        @account.dashboards.destroy_all
        @account.features.team_dashboard.destroy!
        User.reset_current
      end
    end
    it("shared dashboard create with group visibility and without group id 400") do
      begin
        @account.dashboards.destroy_all
        @account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        create_shared_dashboards
        create_atributes = { "name" => "Team Dashboard", "widgets" => ([{ "name" => "All Tickets", "type" => 0, "module_type" => 1, "width" => 1, "height" => 1, "x" => 0, "y" => 0, "config_data" => ({ "filter_id" => "all_tickets" }) }]), "visibility" => ({ "visibility" => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents] }) }
        post(:create, controller_params(wrap_cname(create_atributes).merge(version: "private", loaded_at: Dashboard::Board.first.updated_at.to_i), false))
        assert_response(400)
        errors = [visibility_group_error]
        match_json(errors)
      ensure
        @account.dashboards.destroy_all
        @account.features.team_dashboard.destroy!
      end
    end
    it("dashboard index 200") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        @account.dashboards.create(name: "My Dashboard", user_id: @agent.id)
        get(:index, controller_params(version: "private"))
        response_hash = JSON.parse(response.body).deep_symbolize_keys
        assert_response(200)
        expect(response_hash[:dashboards].uniq.count).to(eq(Dashboard::Board.all.count))
        expect(response_hash[:dashboards].uniq.select { |item| item[:is_shared] }.count).to(eq(Dashboard::Board.where(is_shared: true).count))
        expect(Dashboard::Board.where(is_shared: false).present?).to(eq(true)))
      ensure
        @account.features.team_dashboard.destroy!
        @account.dashboards.destroy_all
      end
    end
    it("shared dashboard destroy 200") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        create_shared_dashboards
        dashboard_id = @agent.agent.shared_dashboards.first.id
        delete(:destroy, controller_params(version: "private", id: dashboard_id))
        assert_response(200)
        expect(Dashboard::Board.where(id: dashboard_id).blank?).to(eq(true)))
      ensure
        @account.features.team_dashboard.destroy!
        @account.dashboards.destroy_all
      end
    end
    it("shared dashboard show 200") do
      begin
        (@agent.agent.shared_dashboards.destroy_all
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        create_shared_dashboards
        item = @agent.agent.shared_dashboards.first
        get(:show, controller_params(version: "private", id: item.id))
        response_hash = JSON.parse(response.body)
        assert_response(200)
        response_blueprint = Dashboard::BoardBlueprint.render_as_json(item, view: :dashboard_details, root: :dashboard, meta: ({ groups: GroupBlueprint.render(@agent.agent.groups, view: :basic) }))
        if item&.updated_by_user
          expect(response_hash.dig("user", "id")).to(eq(item.updated_by_user.id))
          response_blueprint[:user] = { id: item.updated_by_user.id, name: item.updated_by_user.name }
        end
        expect(response_hash).to match_json_expression(response_blueprint))
      ensure
        @agent.agent.shared_dashboards.destroy_all
      end
    end
    it 'shared dashboard show updated by user' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      @account.features.team_dashboard.create
      create_shared_dashboards
      item = @agent.agent.shared_dashboards.first
      item.update(updated_by: @agent)
      get :show, controller_params(version: 'private', id: item.id)
      expect(response).to have_http_status(:ok)
      expect(parsed_response['dashboard']['updated_at']).to eq(item.updated_at.utc.iso8601)
      expect(parsed_response['dashboard']['updated_by_id']).to eq(item.updated_by)
      expect(parsed_response['user']).to eq('id' => item.updated_by, 'name' => item.updated_by_user.name)
    end
    it("my dashboard show 200") do
      allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
      get(:show, controller_params({ version: "private" }, false))
      assert_response(200)
      response_hash = JSON.parse(response.body)
      expect(response_hash).to match_json_expression(Dashboard::BoardBlueprint.render_as_json(@agent.agent.default_dashboard, view: :dashboard_details, root: :dashboard, meta: ({ groups: GroupBlueprint.render(@agent.agent.groups, view: :basic) })))
    end

    it("shared dashboard clone with myself visibility 201") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        create_shared_dashboards
        clone_params = { "name" => "copy of dashboard", "visibility" => ({ "visibility" => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        post(:clone, controller_params(wrap_cname(clone_params).merge(version: "private", id: @agent.agent.shared_dashboards.first.id), false))
        assert_response(201)
        response_hash = JSON.parse(response.body)
        item = Dashboard::Board.find_by(id: response_hash["dashboard"]["id"])
        expect(response_hash).to match_json_expression(Dashboard::BoardBlueprint.render_as_json(item, view: :dashboard_details, root: :dashboard))
        item.destroy!)
      ensure
        @account.dashboards.destroy_all
      end
    end
    it("my dashboard update without loaded param 400") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        type = Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["scorecard"]
        widget = widget_builder(name: "Scorecard Widget", type: type, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:task], width: ::Dashboard::Constants::WIDGET_WIDTH_MAPPER[type], height: ::Dashboard::Constants::WIDGET_HEIGHT_MAPPER[type], x: 1, y: 1, filter_id: 1).except(:threshold_min)
        params = { widgets: ([widget]), loaded_at: "" }
        put(:update, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        errors = [loaded_at_error]
        match_json(errors))
      ensure
        @account.features.team_dashboard.destroy!

      end
    end
    it("my dashboard clone with invalid params 400") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        clone_atributes = { name: "", visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] }) }
        post(:clone, controller_params(wrap_cname(clone_atributes).merge(version: "private"), false))
        assert_response(400)
        errors = [visbility_clone_error, name_error]
        match_json(errors))
      ensure
        @account.features.team_dashboard.destroy!

      end
    end
    it("shared dashboard create with achievement widget 400") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        @account.features.gamification.create
        @account.features.gamification_enable.create
        type = Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["achievement"]
        widget = widget_builder(name: "Achievement Widget", type: type, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], width: ::Dashboard::Constants::WIDGET_WIDTH_MAPPER[type], height: ::Dashboard::Constants::WIDGET_HEIGHT_MAPPER[type], x: 1, y: 1, filter_id: "")
        params = { widgets: ([widget]), name: "Team Dashboard", visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        post(:create, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        errors = [achievement_unsupported_widget]
        match_json(errors))
      ensure
        @account.features.team_dashboard.destroy!
        @account.features.gamification.destroy!
        @account.features.gamification_enable.destroy!

      end
    end
    it("shared dashboard update with achievement widget 400") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        @account.features.gamification.create
        @account.features.gamification_enable.create
        type = Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["achievement"]
        create_shared_dashboards
        widget = widget_builder(name: "Achievement Widget", type: type, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], width: ::Dashboard::Constants::WIDGET_WIDTH_MAPPER[type], height: ::Dashboard::Constants::WIDGET_HEIGHT_MAPPER[type], x: 1, y: 1, filter_id: "")
        params = { name: "Team Dashboard", widgets: ([widget]), visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }), loaded_at: @agent.agent.shared_dashboards.first.updated_at.to_i }
        put(:update, controller_params(wrap_cname(params).merge(version: "private", id: @agent.agent.shared_dashboards.first.id), false))
        assert_response(400)
        errors = [achievement_unsupported_widget]
        match_json(errors))
      ensure
        @account.features.team_dashboard.destroy!
        @account.features.gamification.destroy!
        @account.features.gamification_enable.destroy!
        @account.dashboards.destroy_all
      end
    end
    it("shared dashboard create with invalid visibility 400") do
      begin
        @account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        create_atributes = { name: "Team Dashboard", visibility: ({ visibility: 101 }) }
        post(:create, controller_params(wrap_cname(create_atributes).merge(version: "private"), false))
        assert_response(400)
        errors = [visibility_error]
        match_json(errors)
      ensure
        @account.features.team_dashboard.destroy!
      end
    end
    it("shared dashboard destroy without team dashboard feature 403") do
      begin
        (@account.features.team_dashboard.destroy!
        create_shared_dashboards
        dashboard_id = @agent.agent.shared_dashboards.first.id
        delete(:destroy, controller_params(version: "private", id: dashboard_id))
        assert_response(403)
        match_json(team_dashboard_feature_error))
      ensure
        @account.features.team_dashboard.create
        @account.dashboards.destroy_all
      end
    end
    it("shared dashboard show without team dashboard feature 403") do
      begin
        (@account.features.team_dashboard.destroy!
        create_shared_dashboards
        dashboard_id = @agent.agent.shared_dashboards.first.id
        get(:show, controller_params(version: "private", id: dashboard_id))
        assert_response(403)
        match_json(team_dashboard_feature_error))
      ensure
        @account.features.team_dashboard.create
        @account.dashboards.destroy_all
      end
    end
    it("shared dashboard update without team dashboard feature 403") do
      begin
        (@account.features.team_dashboard.destroy!
        create_shared_dashboards
        dashboard = @agent.agent.shared_dashboards.first
        params = { name: "Team Dashboard", visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }), loaded_at: dashboard.updated_at.to_i }
        put(:update, controller_params(wrap_cname(params).merge(version: "private", id: dashboard.id), false))
        assert_response(403)
        match_json(team_dashboard_feature_error))
      ensure
        @account.features.team_dashboard.create
        @account.dashboards.destroy_all
      end
    end
    it("shared dashboard clone without team dashboard feature 403") do
      begin
        (@account.features.team_dashboard.destroy!
        params = { name: "Clone Dashboard", visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        create_shared_dashboards
        dashboard_id = @agent.agent.shared_dashboards.first.id
        post(:clone, controller_params(wrap_cname(params).merge(version: "private", id: dashboard_id), false))
        assert_response(403)
        match_json(team_dashboard_feature_error))
      ensure
        @account.features.team_dashboard.create
        @account.dashboards.destroy_all
      end
    end
    it("shared dashboard more info without team dashboard feature 403") do
      begin
        (@account.features.team_dashboard.destroy!
        create_shared_dashboards
        dashboard_id = @agent.agent.shared_dashboards.first.id
        get(:more_info, controller_params(version: "private", id: dashboard_id))
        assert_response(403)
        match_json(team_dashboard_feature_error))
      ensure
        @account.features.team_dashboard.create
        @account.dashboards.destroy_all
      end
    end
    it("shared dashboard max limit without increase error") do
      @agent.agent.shared_dashboards.destroy_all
      @account.features.team_dashboard.create
      5.times { create_shared_dashboards }
      dashboard_id = @agent.agent.shared_dashboards.first.id
      params = { "name" => "copy of dashboard", "visibility" => ({ "visibility" => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
      post(:clone, controller_params(wrap_cname(params).merge(version: "private", id: dashboard_id), false))
      assert_response(201)
    end
    it("shared dashboard max limit with increase error") do
      begin
        @agent.agent.shared_dashboards.destroy_all
        @account.features.team_dashboard.create
        20.times { create_shared_dashboards }
        dashboard_id = @agent.agent.shared_dashboards.first.id
        params = { "name" => "copy of dashboard", "visibility" => ({ "visibility" => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        post(:clone, controller_params(wrap_cname(params).merge(version: "private", id: dashboard_id), false))
        assert_response(400)
      ensure
        (@agent.agent.shared_dashboards.destroy_all
        create_shared_dashboards)
      end
    end
    it("shared dashboard create without gamification feature") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        @account.features.gamification.destroy!
        @account.features.gamification_enable.destroy!
        type = Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["leaderboard"]
        widget = widget_builder(name: "Leaderboard Widget", type: type, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], width: ::Dashboard::Constants::WIDGET_WIDTH_MAPPER[type], height: ::Dashboard::Constants::WIDGET_HEIGHT_MAPPER[type], x: 1, y: 1, filter_id: "")
        params = { name: "Dashboard", widgets: ([widget]), visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        post(:create, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        errors = [gamification_feature_error]
        match_json(errors))
      ensure
        @account.features.team_dashboard.destroy!

      end
    end
    it("shared dashboard create without round robin feature") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        @account.features.round_robin.destroy!
        type = Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["agent_availability"]
        widget = widget_builder(name: "Agent Availability Widget", type: type, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], width: ::Dashboard::Constants::WIDGET_WIDTH_MAPPER[type], height: ::Dashboard::Constants::WIDGET_HEIGHT_MAPPER[type], x: 1, y: 1, group: 1)
        params = { name: "Team Dashboard", widgets: ([widget]), visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        post(:create, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        errors = [round_robin_feature_error]
        match_json(errors))
      ensure
        @account.features.team_dashboard.destroy!

      end
    end
    it("shared dashboard create without round robin group") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        @account.features.round_robin.create
        Group.first.update(ticket_assign_type: false)
        type = Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["agent_availability"]
        widget = widget_builder(name: "Agent Availability Widget", type: type, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], width: ::Dashboard::Constants::WIDGET_WIDTH_MAPPER[type], height: ::Dashboard::Constants::WIDGET_HEIGHT_MAPPER[type], x: 1, y: 1, group: 1)
        params = { name: "Team Dashboard", widgets: ([widget]), visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        post(:create, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        errors = [round_robin_group_error]
        match_json(errors))
      ensure
        @account.features.team_dashboard.destroy!

      end
    end
    it("shared dashboard create without user privilege") do
      begin
        (@account.features.team_dashboard.create
        @account.features.round_robin.create
        @account.groups.first.update(ticket_assign_type: true)
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        allow_any_instance_of(User).to(receive(:privilege?).with(:manage_agent_availability).and_return(false))
        type = Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["agent_availability"]
        widget = widget_builder(name: "Agent Availability Widget", type: type, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], width: ::Dashboard::Constants::WIDGET_WIDTH_MAPPER[type], height: ::Dashboard::Constants::WIDGET_HEIGHT_MAPPER[type], x: 1, y: 1, group: 1)
        params = { name: "Team Dashboard", widgets: ([widget]), visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        post(:create, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        errors = [agent_availability_user_access_error]
        match_json(errors))
      ensure
        @account.features.team_dashboard.destroy!

      end
    end
    it("dashboard create without freshvisuals feature") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        @account.features.freshvisuals.destroy!
        type = Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["avg_resolution"]
        widget = widget_builder(name: "Average Resolution Widget", type: type, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], width: ::Dashboard::Constants::WIDGET_WIDTH_MAPPER[type], height: ::Dashboard::Constants::WIDGET_HEIGHT_MAPPER[type], x: 1, y: 1, filter_id: "")
        params = { "name" => "Dashboard", "widgets" => ([widget]), "visibility" => ({ "visibility" => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        post(:create, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        errors = [freshvisuals_feature_error]
        match_json(errors))
      ensure
        @account.features.team_dashboard.destroy!

      end
    end
    it("shared dashboard create for es widget count 400") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        widgets = []
        type = Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["scorecard"]
        widget = widget_builder(name: "Scorecard Widget", type: type, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], width: ::Dashboard::Constants::WIDGET_WIDTH_MAPPER[type], height: ::Dashboard::Constants::WIDGET_HEIGHT_MAPPER[type], x: 1, y: 1, filter_id: "unresolved", threshold_min: 1)
        21.times { (widgets << widget) }
        params = { name: "Team Dashboard", widgets: widgets, visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        post(:create, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        message = JSON.parse(response.body)["errors"].first["message"]
        message = JSON.parse(message)
        expect(message).to match_json_expression("es_widget" => "20"))
      ensure
        @account.features.team_dashboard.destroy!
      end
    end

    it("shared dashboard create for freshvisuals widget count 400") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        @account.features.freshvisuals.create
        widgets = []
        type = Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["sla"]
        widget = widget_builder(name: "Ticket SLA Metric", type: type, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], width: ::Dashboard::Constants::WIDGET_WIDTH_MAPPER[type], height: ::Dashboard::Constants::WIDGET_HEIGHT_MAPPER[type], x: 1, y: 1, group: -1)
        4.times { (widgets << widget) }
        params = { name: "Team Dashboard", widgets: widgets, visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        post(:create, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        message = JSON.parse(response.body)["errors"].first["message"]
        message = JSON.parse(message)
        expect(message).to match_json_expression("freshvisual" => "3"))
      ensure
        @account.features.team_dashboard.destroy!
        @account.features.freshvisuals.destroy!
      end
    end
    it("shared dashboard create for agent availability widget count 400") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        @account.features.round_robin.create
        @account.groups.first.update(ticket_assign_type: true)
        widgets = []
        type = Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["agent_availability"]
        widget = widget_builder(name: "Agent Availability", type: type, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], width: ::Dashboard::Constants::WIDGET_WIDTH_MAPPER[type], height: ::Dashboard::Constants::WIDGET_HEIGHT_MAPPER[type], x: 1, y: 1, group: Group.first.id)
        4.times { (widgets << widget) }
        params = { name: "Team Dashboard", widgets: widgets, visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        post(:create, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        message = JSON.parse(response.body)["errors"].first["message"]
        expect(message).equal?("Invalid group for Agent Availability widget"))
      ensure
        @account.features.team_dashboard.destroy!
        @account.features.round_robin.destroy!

      end
    end
    it("shared dashboard create for leaderboard widget count 400") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        @account.features.gamification.create
        @account.features.gamification_enable.create
        widgets = []
        type = Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["leaderboard"]
        widget = widget_builder(name: "Leaderboard Widget", type: type, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], width: ::Dashboard::Constants::WIDGET_WIDTH_MAPPER[type], height: ::Dashboard::Constants::WIDGET_HEIGHT_MAPPER[type], x: 1, y: 1)
        2.times { (widgets << widget) }
        params = { name: "Team Dashboard", widgets: widgets, visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        post(:create, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        message = JSON.parse(response.body)["errors"].first["message"]
        message = JSON.parse(message)
        expect(message).to match_json_expression("leaderboard" => "1"))
      ensure
        @account.features.team_dashboard.destroy!
        @account.features.gamification.destroy!
        @account.features.gamification_enable.destroy!

      end
    end
    it("my dashboard update for achievements widget count 400") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        @account.features.gamification.create
        @account.features.gamification_enable.create
        create_widget_based_dashboards
        widgets = []
        type = Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["achievement"]
        widget = widget_builder(name: "Achievement Widget", type: type, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], width: ::Dashboard::Constants::WIDGET_WIDTH_MAPPER[type], height: ::Dashboard::Constants::WIDGET_HEIGHT_MAPPER[type], x: 1, y: 1)
        2.times { (widgets << widget) }
        params = { widgets: widgets, loaded_at: @agent.agent.default_dashboard.updated_at.to_i }
        put(:update, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        message = JSON.parse(response.body)["errors"].first["message"]
        message = JSON.parse(message)
        expect(message).to match_json_expression("achievement" => "1"))
      ensure
        @account.features.team_dashboard.destroy!
        @account.features.gamification.destroy!
        @account.features.gamification_enable.destroy!
        @account.dashboards.destroy_all
      end
    end
    it("shared dashboard create with invalid scorecard widget values 400") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        widget = widget_builder(name: "", type: Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["scorecard"], module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], width: 2, height: 2, x: Faker::Lorem.characters(number: 10), y: Faker::Lorem.characters(number: 10), filter_id: "", threshold_min: Faker::Lorem.characters(number: 30), threshold_alert: Faker::Lorem.characters(number: 30), color: "")
        params = { name: "Team Dashboard", widgets: ([widget]), visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        post(:create, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        errors = [cant_be_blank_error_mandatory_field('name'), x_error, y_error, height_error("Score Card"), width_error("Score Card"), module_type_error("Score Card"), cant_be_blank_error_mandatory_field('filter_id'), threshold_min_error, threshold_alert_error, color_error]
        match_json(errors))
      ensure
        @account.features.team_dashboard.destroy!

      end
    end
    it("shared dashboard create with invalid scorecard widget config values 400") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        type = Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["scorecard"]
        widget = widget_builder(name: "Scorecard Widget", type: type, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:task], width: ::Dashboard::Constants::WIDGET_WIDTH_MAPPER[type], height: ::Dashboard::Constants::WIDGET_HEIGHT_MAPPER[type], x: 1, y: 1, filter_id: Faker::Lorem.characters(number: 30), sub_filter_id: Faker::Lorem.characters(number: 30), category: Faker::Lorem.characters(number: 30), group: Faker::Lorem.characters(number: 30), threshold_min: 10, threshold_alert: 20, color: Faker::Lorem.characters(number: 30))
        params = { name: "Team Dashboard", widgets: ([widget]), visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        post(:create, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        errors = [filter_error("Score Card"), critical_error, color_error, group_must_be_blank_error, category_must_be_blank_error, sub_filter_error]
        match_json(errors))
      ensure
        @account.features.team_dashboard.destroy!

      end
    end
    it("shared dashboard create with invalid barchart widget values 400") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        widget = widget_builder(name: "", type: Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["barchart"], module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], width: 1, height: 1, x: Faker::Lorem.characters(number: 10), y: Faker::Lorem.characters(number: 10), filter_id: "", category: "")
        params = { name: "Team Dashboard", widgets: ([widget]), visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        post(:create, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        errors = [cant_be_blank_error_mandatory_field('name'), x_error, y_error, height_error("Bar Chart"), width_error("Bar Chart"), module_type_error("Bar Chart"), cant_be_blank_error_mandatory_field('filter_id'), cant_be_blank_error_mandatory_field('category')]
        match_json(errors))
      ensure
        @account.features.team_dashboard.destroy!

      end
    end
    it("shared dashboard create with invalid barchart widget config values 400") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        type = Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["barchart"]
        widget = widget_builder(name: "Barchart Widget", type: type, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], width: ::Dashboard::Constants::WIDGET_WIDTH_MAPPER[type], height: ::Dashboard::Constants::WIDGET_HEIGHT_MAPPER[type], x: 1, y: 1, filter_id: Faker::Lorem.characters(number: 30), sub_filter_id: Faker::Lorem.characters(number: 30), category: Faker::Lorem.characters(number: 30), group: Faker::Lorem.characters(number: 30), threshold_min: Faker::Lorem.characters(number: 30), threshold_alert: Faker::Lorem.characters(number: 30), color: Faker::Lorem.characters(number: 30))
        params = { name: "Team Dashboard", widgets: ([widget]), visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        post(:create, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        errors = [filter_error("Bar Chart"), group_must_be_blank_error, sub_filter_must_be_blank_error, threshold_min_must_be_blank_error, threshold_alert_must_be_blank_error, color_must_be_blank_error, category_error("Bar Chart")]
        match_json(errors))
      ensure
        @account.features.team_dashboard.destroy!

      end
    end
    it("shared dashboard create with invalid piechart widget values 400") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        widget = widget_builder(name: "", type: Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["piechart"], module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], width: 1, height: 1, x: Faker::Lorem.characters(number: 10), y: Faker::Lorem.characters(number: 10), filter_id: "", category: "")
        params = { name: "Team Dashboard", widgets: ([widget]), visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        post(:create, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        errors = [cant_be_blank_error_mandatory_field('name'), x_error, y_error, height_error("Donut Chart"), width_error("Donut Chart"), module_type_error("Donut Chart"), cant_be_blank_error_mandatory_field('filter_id'), cant_be_blank_error_mandatory_field('category')]
        match_json(errors))
      ensure
        @account.features.team_dashboard.destroy!

      end
    end
    it("shared dashboard create with invalid piechart widget config values 400") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        type = Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["piechart"]
        widget = widget_builder(name: "Piechart Widget", type: type, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], width: ::Dashboard::Constants::WIDGET_WIDTH_MAPPER[type], height: ::Dashboard::Constants::WIDGET_HEIGHT_MAPPER[type], x: 1, y: 1, filter_id: Faker::Lorem.characters(number: 30), sub_filter_id: Faker::Lorem.characters(number: 30), category: Faker::Lorem.characters(number: 30), group: Faker::Lorem.characters(number: 30), threshold_min: Faker::Lorem.characters(number: 30), threshold_alert: Faker::Lorem.characters(number: 30), color: Faker::Lorem.characters(number: 30))
        params = { name: "Team Dashboard", widgets: ([widget]), visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        post(:create, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        errors = [filter_error("Donut Chart"), group_must_be_blank_error, sub_filter_must_be_blank_error, threshold_min_must_be_blank_error, threshold_alert_must_be_blank_error, color_must_be_blank_error, category_error("Donut Chart")]
        match_json(errors))
      ensure
        @account.features.team_dashboard.destroy!

      end
    end
    it("shared dashboard create with invalid agent availability widget values 400") do
      begin
        @account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        @account.features.round_robin.create
        @account.groups.first.update(ticket_assign_type: true)
        widget = widget_builder(
          name: '',
          type: Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['agent_availability'],
          module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket],
          width: 1,
          height: 1,
          x: Faker::Lorem.characters(number: 10),
          y: Faker::Lorem.characters(number: 10),
          filter_id: Faker::Lorem.characters(number: 30),
          sub_filter_id: Faker::Lorem.characters(number: 30),
          category: Faker::Lorem.characters(number: 30),
          group: "z#{Faker::Lorem.characters(number: 29)}",
          threshold_min: Faker::Lorem.characters(number: 30),
          threshold_alert: Faker::Lorem.characters(number: 30),
          color: Faker::Lorem.characters(number: 30)
        )
        params = { name: "Team Dashboard", widgets: ([widget]), visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        post(:create, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        errors = [cant_be_blank_error_mandatory_field('name'), x_error, y_error, height_error("Agent Availability"), width_error("Agent Availability"), module_type_error("Agent Availability"), filter_must_be_blank_error, category_must_be_blank_error, sub_filter_must_be_blank_error, threshold_min_must_be_blank_error, threshold_alert_must_be_blank_error, color_must_be_blank_error, group_error("Agent Availability")]
        match_json(errors)
      ensure
        @account.features.team_dashboard.destroy!
        @account.features.round_robin.destroy!

      end
    end
    it("shared dashboard create with invalid ticket sla widget values 400") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        @account.features.freshvisuals.create
        widget = widget_builder(name: "", type: Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["sla"], module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], width: 1, height: 1, x: Faker::Lorem.characters(number: 10), y: Faker::Lorem.characters(number: 10), filter_id: Faker::Lorem.characters(number: 30), sub_filter_id: Faker::Lorem.characters(number: 30), category: Faker::Lorem.characters(number: 30), group: Faker::Lorem.word, threshold_min: Faker::Lorem.characters(number: 30), threshold_alert: Faker::Lorem.characters(number: 30), color: Faker::Lorem.characters(number: 30))
        params = { name: "Team Dashboard", widgets: ([widget]), visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        post(:create, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        errors = [cant_be_blank_error_mandatory_field('name'), x_error, y_error, height_error("Ticket SLA Metrics"), width_error("Ticket SLA Metrics"), module_type_error("Ticket SLA Metrics"), filter_must_be_blank_error, category_must_be_blank_error, sub_filter_must_be_blank_error, threshold_min_must_be_blank_error, threshold_alert_must_be_blank_error, color_must_be_blank_error, group_error("Ticket SLA Metrics")]
        match_json(errors))
      ensure
        @account.features.team_dashboard.destroy!

      end
    end
    it("shared dashboard create with invalid avg resolution widget values 400") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        @account.features.freshvisuals.create
        widget = widget_builder(name: "", type: Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["avg_resolution"], module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], width: 1, height: 1, x: Faker::Lorem.characters(number: 10), y: Faker::Lorem.characters(number: 10), filter_id: Faker::Lorem.characters(number: 30), sub_filter_id: Faker::Lorem.characters(number: 30), category: Faker::Lorem.characters(number: 30), group: Faker::Lorem.word, threshold_min: Faker::Lorem.characters(number: 30), threshold_alert: Faker::Lorem.characters(number: 30), color: Faker::Lorem.characters(number: 30))
        params = { name: "Team Dashboard", widgets: ([widget]), visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        post(:create, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        errors = [cant_be_blank_error_mandatory_field('name'), x_error, y_error, height_error("Average Resolution Time"), width_error("Average Resolution Time"), module_type_error("Average Resolution Time"), filter_must_be_blank_error, category_must_be_blank_error, sub_filter_must_be_blank_error, threshold_min_must_be_blank_error, threshold_alert_must_be_blank_error, color_must_be_blank_error, group_error("Average Resolution Time")]
        match_json(errors))
      ensure
        @account.features.team_dashboard.destroy!

      end
    end
    it("shared dashboard create with invalid avg first response widget values 400") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        @account.features.freshvisuals.create
        widget = widget_builder(name: "", type: Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["avg_first_response"], module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], width: 1, height: 1, x: Faker::Lorem.characters(number: 10), y: Faker::Lorem.characters(number: 10), filter_id: Faker::Lorem.characters(number: 30), sub_filter_id: Faker::Lorem.characters(number: 30), category: Faker::Lorem.characters(number: 30), group: Faker::Lorem.word, threshold_min: Faker::Lorem.characters(number: 30), threshold_alert: Faker::Lorem.characters(number: 30), color: Faker::Lorem.characters(number: 30))
        params = { name: "Team Dashboard", widgets: ([widget]), visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        post(:create, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        errors = [cant_be_blank_error_mandatory_field('name'), x_error, y_error, height_error("Average First Response Time"), width_error("Average First Response Time"), module_type_error("Average First Response Time"), filter_must_be_blank_error, category_must_be_blank_error, sub_filter_must_be_blank_error, threshold_min_must_be_blank_error, threshold_alert_must_be_blank_error, color_must_be_blank_error, group_error("Average First Response Time")]
        match_json(errors))
      ensure
        @account.features.team_dashboard.destroy!

      end
    end
    it("shared dashboard create with invalid leaderboard widget values 400") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        @account.features.gamification.create
        @account.features.gamification_enable.create
        widget = widget_builder(name: "", type: Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["leaderboard"], module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], width: 1, height: 1, x: Faker::Lorem.characters(number: 10), y: Faker::Lorem.characters(number: 10), filter_id: Faker::Lorem.characters(number: 30), sub_filter_id: Faker::Lorem.characters(number: 30), category: Faker::Lorem.characters(number: 30), group: Faker::Lorem.characters(number: 30), threshold_min: Faker::Lorem.characters(number: 30), threshold_alert: Faker::Lorem.characters(number: 30), color: Faker::Lorem.characters(number: 30))
        params = { name: "Team Dashboard", widgets: ([widget]), visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
        post(:create, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        errors = [cant_be_blank_error_mandatory_field('name'), x_error, y_error, height_error("Leaderboard"), width_error("Leaderboard"), module_type_error("Leaderboard"), filter_must_be_blank_error, category_must_be_blank_error, sub_filter_must_be_blank_error, threshold_min_must_be_blank_error, threshold_alert_must_be_blank_error, color_must_be_blank_error, group_must_be_blank_error]
        match_json(errors))
      ensure
        @account.features.team_dashboard.destroy!
        @account.features.gamification.destroy!
        @account.features.gamification_enable.destroy!

      end
    end
    it("my dashboard update with invalid achievement widget values 400") do
      begin
        (allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        @account.features.gamification.create
        @account.features.gamification_enable.create
        widget = widget_builder(name: "", type: Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["achievement"], module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], width: 1, height: 1, x: Faker::Lorem.characters(number: 10), y: Faker::Lorem.characters(number: 10), filter_id: Faker::Lorem.characters(number: 30), sub_filter_id: Faker::Lorem.characters(number: 30), category: Faker::Lorem.characters(number: 30), group: Faker::Lorem.characters(number: 30), threshold_min: Faker::Lorem.characters(number: 30), threshold_alert: Faker::Lorem.characters(number: 30), color: Faker::Lorem.characters(number: 30))
        create_shared_dashboards
        @account.dashboards.first.update(is_shared: false)
        params = { widgets: ([widget]), loaded_at: @agent.agent.default_dashboard.updated_at.to_i }
        put(:update, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        errors = [cant_be_blank_error_mandatory_field('name'), x_error, y_error, height_error("Achievements"), width_error("Achievements"), module_type_error("Achievements"), filter_must_be_blank_error, category_must_be_blank_error, sub_filter_must_be_blank_error, threshold_min_must_be_blank_error, threshold_alert_must_be_blank_error, color_must_be_blank_error, group_must_be_blank_error]
        match_json(errors))
      ensure
        @account.features.gamification.destroy!
        @account.features.gamification_enable.destroy!
        @account.dashboards.destroy_all
      end
    end
    it("my dashboard update with invalid widget type 400") do
      begin
        (allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        widget = widget_builder(name: "", type: 101, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], width: 1, height: 1, x: 1, y: 1, filter_id: "")
        create_shared_dashboards
        @account.dashboards.first.update(is_shared: false)
        params = { widgets: ([widget]), loaded_at: @agent.agent.default_dashboard.updated_at.to_i }
        put(:update, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(400)
        errors = [type_error]
        match_json(errors))
      ensure
        @account.dashboards.destroy_all
      end
    end
    it("my dashboard update with achievement widget 200") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        @account.features.gamification.create
        @account.features.gamification_enable.create
        create_shared_dashboards
        @account.dashboards.first.update(is_shared: false)
        item = @agent.agent.default_dashboard
        widget_id = (item.widgets.find_by(widget_type: Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["achievement"])&.id or create_achievement_widget(item)&.id)
        type = Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["achievement"]
        widget = widget_builder(name: "Achievement Widget", type: type, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], width: ::Dashboard::Constants::WIDGET_WIDTH_MAPPER[type], height: ::Dashboard::Constants::WIDGET_HEIGHT_MAPPER[type], x: 1, y: 1).merge(id: widget_id)
        params = { widgets: ([widget]), loaded_at: item.updated_at.to_i }
        put(:update, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(200)
        response_hash = JSON.parse(response.body)
        expect(response_hash).to match_json_expression(Dashboard::BoardBlueprint.render_as_json(@agent.agent.default_dashboard.reload, view: :dashboard_details, root: :dashboard)))
      ensure
        @account.features.team_dashboard.destroy!
        @account.features.gamification.destroy!
        @account.features.gamification_enable.destroy!
        @account.dashboards.destroy_all
      end
    end
    it("my dashboard update with hidden filter scorecard widgets") do
      begin
        (allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        widgets = []
        ::Dashboard::BoardTestHelper::DASHBOARD_HIDDEN_FILTERS_ID_VS_NAME.each do |filter_id, filter_name|
          (widgets << widget_builder(name: filter_name, type: Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["scorecard"], module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], width: 1, height: 1, x: rand(20), y: rand(20), filter_id: filter_id, threshold_min: 1))
        end
        create_shared_dashboards
        @account.dashboards.first.update(is_shared: false)
        params = { widgets: widgets, loaded_at: @agent.agent.default_dashboard.updated_at.to_i }
        put(:update, controller_params(wrap_cname(params).merge(version: "private"), false))
        assert_response(200)
        response_hash = JSON.parse(response.body)
        expect(response_hash).to match_json_expression(Dashboard::BoardBlueprint.render_as_json(@agent.agent.default_dashboard.reload, view: :dashboard_details, root: :dashboard)))
      ensure
        @account.dashboards.destroy_all
      end
    end
    it("shared dashboard update with hidden filter scorecard widgets") do
      begin
        (@account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        widgets = []
        ::Dashboard::BoardTestHelper::DASHBOARD_HIDDEN_FILTERS_ID_VS_NAME.each do |filter_id, filter_name|
          (widgets << widget_builder(name: filter_name, type: Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["scorecard"], module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], width: 1, height: 1, x: rand(20), y: rand(20), filter_id: filter_id, threshold_min: 1))
        end
        create_shared_dashboards
        item = @agent.agent.shared_dashboards.first
        updated_atributes = { name: "Edit DB", visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] }), loaded_at: item.updated_at.to_i, widgets: widgets }
        put(:update, controller_params(wrap_cname(updated_atributes).merge(version: "private", id: item.id), false))
        assert_response(200)
        response_hash = JSON.parse(response.body)
        expect(response_hash).to match_json_expression(Dashboard::BoardBlueprint.render_as_json(item.reload, view: :dashboard_details, root: :dashboard)))
      ensure
        @account.features.team_dashboard.destroy!
        @account.dashboards.destroy_all
      end
    end

    context 'Manage team dashboards privilege' do
      before_all do
        @account.reload
        @account.features.team_dashboard.create
        @dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: rand(10) }, { module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: rand(10) }])
        @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
        @primary_ws = Workspace.primary_workspace
        @secondary_workspace = create_workspaces({template_type: Workspace::TEMPLATE_TYPE[:hr]})
        @primary_ws.make_current
      end

      def get_agent_with_given_privilege(privilege_list, license_type = Agent.license_types['it_agent'], workspace_id = @primary_ws.display_id)
        admin_role = create_role(role_type: Role::ROLE_TYPES[:admin], name: Faker::Name.name, privilege_list: privilege_list)
        ws_info = {
          workspace_info: [{ workspace_id: workspace_id, observer_of: [], member_of: [], roles: [ {role_id: admin_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']} ]}],
          role: admin_role.id,
          license_type: license_type
        }
        add_test_esm_agent(@account, ws_info)
      end

      def get_dashboard_atributes
        { name: "My dashboard - #{Time.zone.now}", widgets: ([{ name: 'All Tickets', type: 0, module_type: 1, width: 1, height: 1, x: 0, y: 0, config_data: ({ filter_id: 'all_tickets' }) }]), visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
      end

      def get_dashboard
        create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: rand(10) }, { module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: rand(10) }], Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
      end

      # test cases without manage team dashboards privilege

      # test cases for Business Agent in single workspace account with manage team dashboards privilege

      # test cases for Business Agent in multi workspace account with manage team dashboards privilege

      # test cases for IT Agent with manage team dashboards privilege

      # test cases for IT Agent with new visibility agents in workspace along with manage team dashboards privilege

    end

    context 'Problem, Change, Release - watcher filter' do
      [:problem, :change, :release].each do |module_name|
        it "should verify widgets data with #{module_name} I'm watching filter scorecard" do
          allow_any_instance_of(Account).to(receive(:features_included?).and_return(true))
          allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
          create_atributes = { name: Faker::Name.name, 'widgets' => ([{ name: Faker::Name.name, type: 0, 'module_type' => Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name], 'width' => 1, 'height' => 1, 'x' => 0, 'y' => 0, 'config_data' => ({ 'filter_id' => 'monitored_by' }) }]), 'visibility' => ({ 'visibility' => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] }) }
          post(:create, params: controller_params(wrap_cname(create_atributes).merge(version: 'private'), false)[:params])
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          response_hash = JSON.parse(response.body)
          item = Dashboard::Board.find_by(id: response_hash['dashboard']['id'])
          stub_data = fetch_scorecard_stub(item.widgets)
          allow_any_instance_of(Widgets::TrendCount).to(receive(:fetch_count_for_es_widgets).and_return(stub_data))
          get(:widgets_data, controller_params(id: item.id, version: 'private', type: 'es_widget'))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          widget_details = JSON.parse(response.body)['widgets'][0]
          expect(widget_details['id']).to be_eql('monitored_by')
          expect(widget_details['widget_data']).to be_eql(stub_data[:monitored_by])
        end
      end
    end

    it 'should not pass workspace condition in query for shared with me widget' do
      begin
        @account.features.team_dashboard.create
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        obj = Dashboard::Widgets::SearchServiceTrendCount.new(trends: [{id: 31, view: 'ticket_shared_with_me', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], category: nil, sub_filter_id: nil}])
        query_res = obj.send(:construct_trends_query)[0][1]
        expect(query_res.include?('workspace_id')).to be_eql(false)
      ensure
        @account.features.team_dashboard.destroy!
      end
    end

    it 'validate search query params in new_and_my_open widget' do
      expected_query_params = %w(workspace_id created_at status responder_id deleted:false spam:false)
      allow_any_instance_of(Account).to receive(:has_features?).and_return(true)
      allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
      obj = Dashboard::Widgets::SearchServiceTrendCount.new(trends: [{id: 31, view: 'new_and_my_open', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], category: nil, sub_filter_id: nil}])
      query_res = obj.send(:construct_trends_query)[0][1]
      expected_query_params.each do |param|
        expect(query_res.include?(param)).to be_eql(true)
      end
    end

    it 'validate search query params in default filter search - incidents' do
      expected_query_params = %w(workspace_id created_at ticket_type_id:1 deleted:false spam:false)
      allow_any_instance_of(Account).to receive(:has_features?).and_return(true)
      allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
      obj = Dashboard::Widgets::SearchServiceTrendCount.new(trends: [{id: 31, view: 'incidents', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], category: nil, sub_filter_id: nil}])
      query_res = obj.send(:construct_trends_query)[0][1]
      expected_query_params.each do |param|
        expect(query_res.include?(param)).to be_eql(true)
      end
    end

    context 'onboarding filter' do
      it 'should render my_open onboarding filter' do
        obj = Dashboard::Widgets::SearchServiceTrendCount.new(trends: [{id: 31, view: 'my_open', module_type: 7, category: nil, sub_filter_id: nil}])
        query_res = obj.send(:construct_trends_query)
        expect(query_res.flatten.include?('onboardingDashboard')).to be_eql(true)
      end

      it 'should not render my_open onboarding filter when current user is not present' do
        allow(User).to receive(:current).and_return(nil)
        query_res = Onboarding::Filters::CustomRequestFilter.new.my_open_filter
        expect(query_res).to be_eql('status:1,3 AND requester_id:0')
      end

      it 'should render custom onboarding filter' do
        obj = Dashboard::Widgets::SearchServiceTrendCount.new(trends: [{id: 31, view: 'custom', module_type: 7, category: nil, sub_filter_id: nil}])
        query_res = obj.send(:construct_trends_query)
        expect(query_res.flatten.include?('onboardingDashboard')).to be_eql(true)
      end

      it 'should render all_open onboarding filter' do
        obj = Dashboard::Widgets::SearchServiceTrendCount.new(trends: [{id: 31, view: 'all_open', module_type: 7, category: nil, sub_filter_id: nil}])
        query_res = obj.send(:construct_trends_query)
        expect(query_res.flatten.include?('onboardingDashboard')).to be_eql(true)
      end

      it 'should render my_completed onboarding filter when current user is present' do
        obj = Dashboard::Widgets::SearchServiceTrendCount.new(trends: [{id: 31, view: 'my_completed', module_type: 7, category: nil, sub_filter_id: nil}])
        query_res = obj.send(:construct_trends_query)
        expect(query_res.flatten.include?('onboardingDashboard')).to be_eql(true)
      end

      it 'should not render my_completed onboarding filter when current user is not present' do
        allow(User).to receive(:current).and_return(nil)
        query_res = Onboarding::Filters::CustomRequestFilter.new.my_completed_filter
        expect(query_res).to be_eql('status:4 AND requester_id:0')
      end
    end

    context 'custom widget' do
    end

    context 'when the account mode is msp', account_mode: :msp do
      context 'when a new agent is viewing the dashboard' do
        let(:user) { add_test_agent(@account, role: Role.find_by(name: 'Account Admin').id) }

        before do
          login_as(user)
        end

        context 'without team dashboard feature' do
          let(:type) { Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'] }
          let(:widget) { widget_builder( name: 'Scorecard Widget', type: type, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], width: ::Dashboard::Constants::WIDGET_WIDTH_MAPPER[type], height: ::Dashboard::Constants::WIDGET_HEIGHT_MAPPER[type], x: 1, y: 1, filter_id: 'overdue' ) }

          before do
            @account.features.team_dashboard.destroy!
          end

          after do
            @account.features.team_dashboard.create
          end

          it 'renders default dashbaord with necessary modules', testID: '61759766' do
            get(:show, controller_params({ version: 'private' }, false))
            expect(response).to have_http_status(:ok)
            module_types = user.agent.default_dashboard.widgets.map(&:module_type).uniq!
            expect(module_types).to match_array([Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket]])
          end

          it 'updates dashboard with necessary modules', testID: '61759767' do
            get(:show, controller_params({ version: 'private' }, false))
            params = { widgets: [widget], loaded_at: user.agent.default_dashboard.updated_at.to_i }
            put(:update, controller_params(wrap_cname(params).merge(version: 'private'), false))
            expect(response).to have_http_status(:ok)
            item = Dashboard::Board.find_by(id: parsed_response['dashboard']['id'])
            expect(parsed_response).to match_json_expression(Dashboard::BoardBlueprint.render_as_json(item, view: :dashboard_details, root: :dashboard))
            expect(parsed_response['dashboard']['widgets']&.map { |widget| widget['name'] }).to include(widget[:name])
          end

          it 'rejects dashboard update when widget limit exceeded', testID: '61759768' do
            get(:show, controller_params({ version: 'private' }, false))
            widgets = Array.new(20) { widget }
            params = { widgets: widgets, loaded_at: user.agent.default_dashboard.updated_at.to_i }
            put(:update, controller_params(wrap_cname(params).merge(version: 'private'), false))
            expect(response).to have_http_status(:bad_request)
            match_json([bad_request_error_pattern('max_reached', '{"es_widget":"15"}', code: :invalid_value)])
          end
        end

        context 'with team dashboard feature' do
          before do
            @account.features.team_dashboard.create
          end

          context '#create' do
            let(:dashboard_attributes) { { name: "My dashboard - #{Time.zone.now}", widgets: ([{ name: 'All Tickets', type: 0, module_type: 1, width: 1, height: 1, x: 0, y: 0, config_data: ({ filter_id: 'all_tickets' }) }]), visibility: { visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] } } }
            let(:group) { create_group_with_agents(@account, { workspace_id: 1, agent_list: [user.id] }) }

            it 'should be able to create a new dashboard with visibility as myself', testID: '61759769' do
              post :create, controller_params(wrap_cname(dashboard_attributes).merge(version: 'private'), false)
              expect(response).to have_http_status(:created)
              item = Dashboard::Board.find_by(id: parsed_response['dashboard']['id'])
              expect(parsed_response['dashboard']['visibility']['visibility']).to eql(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me])
              expect(parsed_response).to match_json_expression(Dashboard::BoardBlueprint.render_as_json(item, view: :dashboard_details, root: :dashboard))
            end

            it 'should be able to create a new dashboard with visibility as agent groups', testID: '61759770' do
              dashboard_attributes[:visibility][:group_id] = group.id
              dashboard_attributes[:visibility][:visibility] = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents]
              post :create, controller_params(wrap_cname(dashboard_attributes).merge(version: 'private'), false)
              expect(response).to have_http_status(:created)
              item = Dashboard::Board.find_by(id: parsed_response['dashboard']['id'])
              expect(parsed_response['dashboard']['visibility']['visibility']).to eql(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents])
              expect(parsed_response).to match_json_expression(Dashboard::BoardBlueprint.render_as_json(item, view: :dashboard_details, root: :dashboard))
            end

            it 'should be able to create a new dashboard with visibility as all agents', testID: '61759771' do
              dashboard_attributes[:visibility][:visibility] = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]
              post :create, controller_params(wrap_cname(dashboard_attributes).merge(version: 'private'), false)
              expect(response).to have_http_status(:created)
              item = Dashboard::Board.find_by(id: parsed_response['dashboard']['id'])
              expect(parsed_response['dashboard']['visibility']['visibility']).to eql(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
              expect(parsed_response).to match_json_expression(Dashboard::BoardBlueprint.render_as_json(item, view: :dashboard_details, root: :dashboard))
            end

            context 'when dashboard limit is exceeded' do
              before do
                stub_const('Dashboard::Constants::SHARED_DASHBOARD_MAX_COUNT', 5)
                5.times do
                  create_dashboard_with_widgets(user, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: 'all_tickets' }, { module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: 'all_tickets' }], Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
                end
              end

              it 'should prevent user from creating dashboard', testID: '61759772' do
                post :create, controller_params(wrap_cname(dashboard_attributes).merge(version: 'private'), false)
                expect(response).to have_http_status(:bad_request)
                expect(parsed_response['errors']).to be_present
                expect(parsed_response['errors'].first['field']).to eql('max_dashboard_reached')
              end
            end

            context 'when visibility is set as agents in workspace' do
              before do
                dashboard_attributes[:visibility][:visibility] = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents]
              end

              it 'should throw validation error', testID: '61759773' do
                post :create, controller_params(wrap_cname(dashboard_attributes).merge(version: 'private'), false)
                expect(response).to have_http_status(:bad_request)
                match_json([bad_request_error_pattern('visibility', I18n.t('validation.dashboard.invalid_visibility'))])
              end
            end

            context 'when workspace_id attribute is passed within visibility' do
              before do
                dashboard_attributes[:visibility][:visibility] = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]
                dashboard_attributes[:visibility][:workspace_id] = Faker::Number.number(digits: 2)
              end

              it 'should throw validation error', testID: '61759774' do
                post :create, controller_params(wrap_cname(dashboard_attributes).merge(version: 'private'), false)
                expect(response).to have_http_status(:bad_request)
                match_json([bad_request_error_pattern('workspace_id', :invalid_field)])
              end
            end

            context 'when privilege is not there' do
              before do
                allow_any_instance_of(User).to receive(:privilege?).with(:manage_agents, nil, options: ({account_level_access: false, workspace_id: nil })).and_return(false)
                allow_any_instance_of(User).to receive(:privilege?).with(:manage_team_dashboards, nil, options: ({account_level_access: false, workspace_id: nil })).and_return(false)
              end

              it 'should not allow user to create the dashboard', testID: '61759775' do
                expect_any_instance_of(User).to receive(:privilege?).with(:manage_agents, nil, options: ({account_level_access: false, workspace_id: nil })).at_most(:once)
                post :create, controller_params(wrap_cname(dashboard_attributes).merge(version: 'private'), false)
                expect(response).to have_http_status(:forbidden)
                match_json(request_error_pattern(:access_denied))
              end
            end
          end

          context '#index' do
            before do
              @account.dashboards.destroy_all
              5.times do
                create_dashboard_with_widgets(user, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: 'all_tickets' }, { module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: 'all_tickets' }], Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
              end
            end

            it 'should list the dashboards', testID: '61759776' do
              get :index, params: controller_params({ version: 'private' }, false)[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['dashboards'].count).to be(5)
            end
          end

          context '#show' do
            context 'when visibility is myself' do
              let(:dashboard) { create_dashboard_with_widgets(user, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: 'all_tickets' }, { module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: 'all_tickets' }], Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]) }

              it 'should show dashboard with myself visibility', testID: '61759777' do
                get :show, params: controller_params({ id: dashboard.id, version: 'private' }, false)[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['dashboard']['id']).to eql(dashboard.id)
                expect(parsed_response['dashboard']['visibility']['visibility']).to eql(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me])
              end
            end

            context 'when visibility is agent groups' do
              let(:dashboard) { create_dashboard_with_widgets(user, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: 'all_tickets' }, { module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: 'all_tickets' }], Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents]) }

              context 'when user is present in the group' do
                before do
                  create_group_with_agents(@account, { workspace_id: 1, agent_list: [user.id] })
                end

                it 'should show dashboard with agents in group visibility', testID: '61759778' do
                  get :show, params: controller_params({ id: dashboard.id, version: 'private' }, false)[:params]
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['dashboard']['id']).to eql(dashboard.id)
                  expect(parsed_response['dashboard']['visibility']['visibility']).to eql(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents])
                end
              end

              context 'when user is not present in the group', testID: '61759779' do
                before do
                  create_group_with_agents(@account, { workspace_id: 1, agent_list: [@agent.id] })
                end

                it 'should not show dashboard which got created with agents in group visibility if user not present in group' do
                  get :show, params: controller_params({ id: dashboard.id, version: 'private' }, false)[:params]
                  expect(response).to have_http_status(:forbidden)
                  match_json(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when visibility is all agents' do
              let(:dashboard) { create_dashboard_with_widgets(user, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: 'all_tickets' }, { module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: 'all_tickets' }], Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]) }

              it 'should show dashboard with all agents visibility', testID: '61759780' do
                get :show, params: controller_params({ id: dashboard.id, version: 'private' }, false)[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['dashboard']['id']).to eql(dashboard.id)
                expect(parsed_response['dashboard']['visibility']['visibility']).to eql(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
              end
            end
          end

          context '#update' do
            let(:dashboard) { create_dashboard_with_widgets(user, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: 'all_tickets' }, { module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: 'all_tickets' }], Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]) }

            it 'should be able to update the dashboard', testID: '61759781' do
              updated_atributes = { name: "edit_dashboard - #{Time.zone.now}", visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }), loaded_at: dashboard.db_record.reload.updated_at.to_i }
              put :update, params: controller_params({ board: updated_atributes, id: dashboard.id, version: 'private' }, false)[:params]
              expect(response).to(have_http_status(:ok), http_status_hint(response, :ok))
              expect(parsed_response['dashboard']['name']).to eql(updated_atributes[:name])
              expect(parsed_response['dashboard']['visibility']['visibility']).to eql(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me])
            end

            context 'when visibility is set as agents in workspace' do
              let(:updated_atributes) { { name: "edit_dashboard - #{Time.zone.now}", visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents] }), loaded_at: dashboard.db_record.reload.updated_at.to_i } }

              it 'should throw validation error', testID: '61759782' do
                put :update, params: controller_params({ board: updated_atributes, id: dashboard.id, version: 'private' }, false)[:params]
                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                match_json([bad_request_error_pattern('visibility', I18n.t('validation.dashboard.invalid_visibility'))])
              end
            end

            context 'when workspace_id attribute is passed within visibility' do
              let(:updated_atributes) { { name: "edit_dashboard - #{Time.zone.now}", visibility: ({ workspace_id: Faker::Number.number(digits: 2), visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }), loaded_at: dashboard.db_record.reload.updated_at.to_i } }

              it 'should throw validation error', testID: '61759783' do
                put :update, params: controller_params({ board: updated_atributes, id: dashboard.id, version: 'private' }, false)[:params]
                expect(response).to(have_http_status(:bad_request), http_status_hint(response, :bad_request))
                match_json([bad_request_error_pattern('workspace_id', :invalid_field)])
              end
            end

            context 'when privilege is not present' do
              before do
                allow_any_instance_of(User).to receive(:privilege?).with(:helpdesk_actions, nil, options: ({account_level_access: false, workspace_id: nil })).and_return(false)
                allow_any_instance_of(User).to receive(:privilege?).with(:manage_agents, nil, options: ({account_level_access: false, workspace_id: nil })).and_return(false)
                allow_any_instance_of(User).to receive(:privilege?).with(:manage_team_dashboards, nil, options: ({account_level_access: false, workspace_id: nil })).and_return(false)
              end

              let(:updated_atributes) { { name: "edit_dashboard - #{Time.zone.now}", visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }), loaded_at: dashboard.db_record.reload.updated_at.to_i } }

              it 'should not allow user to update the dashboard', testID: '61759784' do
                put :update, params: controller_params({ board: updated_atributes, id: dashboard.id, version: 'private' }, false)[:params]
                expect(response).to(have_http_status(:forbidden), http_status_hint(response, :forbidden))
                match_json(request_error_pattern(:access_denied))
              end
            end
          end

          context '#destroy' do
            let(:dashboard) { create_dashboard_with_widgets(user, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: 'all_tickets' }, { module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: 'all_tickets' }], Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]) }

            it 'should delete the dashboard', testID: '61759785' do
              delete :destroy, controller_params(version: 'private', id: dashboard.id)
              expect(response).to have_http_status(:ok)
              expect(Dashboard::Board.where(id: dashboard.id)).to be_empty
            end

            context 'when privilege is not present' do
              before do
                allow_any_instance_of(User).to receive(:privilege?).with(:helpdesk_actions, nil, options: ({account_level_access: false, workspace_id: nil })).and_return(false)
                allow_any_instance_of(User).to receive(:privilege?).with(:manage_agents, nil, options: ({account_level_access: false, workspace_id: nil })).and_return(false)
                allow_any_instance_of(User).to receive(:privilege?).with(:manage_team_dashboards, nil, options: ({account_level_access: false, workspace_id: nil })).and_return(false)
              end

              it 'should not allow user to delete the dashboard', testID: '61759786' do
                delete :destroy, controller_params(version: 'private', id: dashboard.id)
                expect(response).to have_http_status(:forbidden)
                match_json(request_error_pattern(:access_denied))
              end
            end
          end

          context '#clone' do
            let(:dashboard) { create_dashboard_with_widgets(user, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: 'all_tickets' }, { module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: 'all_tickets' }], Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]) }

            it 'should be able to clone an existing dashboard', testID: '61759787' do
              clone_params = { name: 'copy of dashboard', visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
              post :clone, controller_params(wrap_cname(clone_params).merge(version: 'private', id: dashboard.id), false)
              expect(response).to have_http_status(:created)
              item = Dashboard::Board.find_by(id: parsed_response['dashboard']['id'])
              expect(parsed_response).to match_json_expression(Dashboard::BoardBlueprint.render_as_json(item, view: :dashboard_details, root: :dashboard))
            end

            context 'when privilege is not present' do
              before do
                allow_any_instance_of(User).to receive(:privilege?).with(:helpdesk_actions, nil, options: ({account_level_access: false, workspace_id: nil })).and_return(false)
                allow_any_instance_of(User).to receive(:privilege?).with(:manage_agents, nil, options: ({account_level_access: false, workspace_id: nil })).and_return(false)
                allow_any_instance_of(User).to receive(:privilege?).with(:manage_team_dashboards, nil, options: ({account_level_access: false, workspace_id: nil })).and_return(false)
              end

              let(:clone_params) { { name: 'copy of dashboard', visibility: ({ visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) } }

              it 'should not allow user to clone the dashboard', testID: '61759788' do
                post :clone, controller_params(wrap_cname(clone_params).merge(version: 'private', id: dashboard.id), false)
                expect(response).to have_http_status(:forbidden)
                match_json(request_error_pattern(:access_denied))
              end
            end
          end

          context '#fetch_filter_data' do
            it 'should throw error for invalid type', testID: '61759789' do
              get :fetch_filter_data, controller_params(version: 'private', type: Faker::Name.name)
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response['code']).to be_eql('invalid_values')
            end

            it 'should fetch filter data for scorecard', testID: '61759790' do
              get :fetch_filter_data, controller_params(version: 'private', type: 'scorecard', filter_id: 'all_tickets', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket])
              expect(response).to have_http_status(:ok)
              expect(parsed_response['preview_data']['module_url']).to be_eql('/a/tickets/view/')
            end

            context '#barchart' do
              context 'when single workspace is present in query hash' do
                it 'should fetch filter data for barchart', testID: '61759791' do
                  get :fetch_filter_data, controller_params(version: 'private', type: 'barchart', filter_id: 'all_tickets', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket])
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['preview_data']['module_url']).to be_eql('/a/tickets/view/')
                end
              end

              context 'when multiple workspaces are present in query hash' do
                before do
                  @account.enable_msp_ws_multi_select!
                end

                after do
                  @account.clear_msp_ws_multi_select!
                end

                let(:workspaces) { Array.new(2) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it]) } }
                let(:workspace_filter_value) { workspaces.map(&:display_id).join(',') }
                let(:basic_filter_params) do
                  get_ticket_filter_params.tap do |params|
                    params[:query_hash] << { condition: 'workspace_id', operator: 'is_in', type: 'default', value: workspace_filter_value }
                    params[:query_hash] = params[:query_hash].map(&:stringify_keys)
                    params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                  end
                end

                let(:filter) { create_ticket_filter({ query_hash: basic_filter_params[:query_hash], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me], user_id: user.id }) }

                it 'should fetch filter data for barchart' do
                  get :fetch_filter_data, controller_params(version: 'private', type: 'barchart', filter_id: filter.id, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], category: 'agent', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['preview_data']['module_url']).to be_eql('/a/tickets/view/')
                end
              end
            end

            it 'should fetch filter data for piechart', testID: '61759792' do
              get :fetch_filter_data, controller_params(version: 'private', type: 'piechart', filter_id: 'all_tickets', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket])
              expect(response).to have_http_status(:ok)
              expect(parsed_response['preview_data']['module_url']).to be_eql('/a/tickets/view/')
            end

            context '#agent_availability' do
              context 'when round robin feature is present' do
                before do
                  @account.features.round_robin.create
                  @account.groups.first.update(ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:round_robin])
                end

                it 'should fetch filter data with round robin feature', testID: '61759793' do
                  get :fetch_filter_data, controller_params(version: 'private', type: 'agent_availability', group: @account.groups.first.id)
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['preview_data'].keys).to include('available', 'unavailable', 'group')
                end
              end

              context 'when round robin feature is not present' do
                before do
                  @account.features.round_robin.destroy!
                end

                after do
                  @account.features.round_robin.create
                end

                it 'should throw error when round robin feature is not present', testID: '61759794' do
                  get :fetch_filter_data, controller_params(version: 'private', type: 'agent_availability', group: Group.first.id)
                  expect(response).to have_http_status(:forbidden)
                  match_json(request_error_pattern(:require_feature, feature: 'round robin'))
                end
              end
            end
          end
        end
      end
    end

    context 'when the account mode is itsm' do
      context 'when a new agent is viewing the dashboard' do
        let(:user) { add_test_agent(@account, role: Role.find_by(name: 'Account Admin').id) }

        before do
          login_as(user)
        end

        context 'with team dashboard feature' do
          before do
            @account.features.team_dashboard.create
          end

          context '#fetch_filter_data' do
            it 'should throw error for invalid type' do
              get :fetch_filter_data, controller_params(version: 'private', type: Faker::Name.name)
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response['code']).to be_eql('invalid_values')
            end

            it 'should fetch filter data for scorecard' do
              get :fetch_filter_data, controller_params(version: 'private', type: 'scorecard', filter_id: 'all_tickets', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket])
              expect(response).to have_http_status(:ok)
              expect(parsed_response['preview_data']['module_url']).to be_eql('/a/tickets/view/')
            end

            it 'should fetch filter data for barchart' do
              get :fetch_filter_data, controller_params(version: 'private', type: 'barchart', filter_id: 'all_tickets', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket])
              expect(response).to have_http_status(:ok)
              expect(parsed_response['preview_data']['module_url']).to be_eql('/a/tickets/view/')
            end

            it 'should fetch filter data for piechart' do
              get :fetch_filter_data, controller_params(version: 'private', type: 'piechart', filter_id: 'all_tickets', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket])
              expect(response).to have_http_status(:ok)
              expect(parsed_response['preview_data']['module_url']).to be_eql('/a/tickets/view/')
            end

            context '#gamification' do
              context 'when gamification feature is present' do
                before do
                  @account.features.gamification.create
                  @account.features.gamification_enable.create
                end

                it 'should fetch filter data for leaderboard' do
                  get :fetch_filter_data, controller_params(version: 'private', type: 'leaderboard')
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['preview_data']).to be_present
                end

                it 'should fetch filter data for achievement' do
                  get :fetch_filter_data, controller_params(version: 'private', type: 'achievement')
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['preview_data']).to be_present
                end
              end

              context 'when gamification feature is not present' do
                before do
                  @account.features.gamification.destroy!
                  @account.features.gamification_enable.destroy!
                end

                after do
                  @account.features.gamification.create
                  @account.features.gamification_enable.create
                end

                it 'should throw error when gamification feature is not present' do
                  get :fetch_filter_data, controller_params(version: 'private', type: 'leaderboard')
                  expect(response).to have_http_status(:unauthorized)
                  expect(response.body).to be_eql('Unauthorized Access')
                end
              end
            end

            context '#agent_availability' do
              context 'when round robin feature is present' do
                before do
                  @account.features.round_robin.create
                  @account.groups.first.update(ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:round_robin])
                end

                it 'should fetch filter data with round robin feature' do
                  get :fetch_filter_data, controller_params(version: 'private', type: 'agent_availability', group: @account.groups.first.id)
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['preview_data'].keys).to include('available', 'unavailable', 'group')
                end
              end

              context 'when round robin feature is not present' do
                before do
                  @account.features.round_robin.destroy!
                end

                after do
                  @account.features.round_robin.create
                end

                it 'should throw error when round robin feature is not present' do
                  get :fetch_filter_data, controller_params(version: 'private', type: 'agent_availability', group: Group.first.id)
                  expect(response).to have_http_status(:forbidden)
                  match_json(request_error_pattern(:require_feature, feature: 'round robin'))
                end
              end
            end

            context '#freshvisuals' do
              context 'when freshvisuals feature is present' do
                before do
                  @account.features.freshvisuals.create
                end

                it 'should fetch filter data for sla' do
                  get :fetch_filter_data, controller_params(version: 'private', type: 'sla', group: -1, duration: 30)
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['preview_data']['url']).to be_present
                end

                it 'should fetch filter data for avg_resolution' do
                  get :fetch_filter_data, controller_params(version: 'private', type: 'avg_resolution', group: -1, duration: 30)
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['preview_data']['url']).to be_present
                end

                it 'should fetch filter data for avg_first_response' do
                  get :fetch_filter_data, controller_params(version: 'private', type: 'avg_first_response', group: -1, duration: 30)
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['preview_data']['url']).to be_present
                end
              end

              context 'when freshvisuals feature is not present' do
                before do
                  @account.features.freshvisuals.destroy!
                end

                after do
                  @account.features.freshvisuals.create
                end

                it 'should throw error when freshvisuals feature is not present' do
                  get :fetch_filter_data, controller_params(version: 'private', type: 'freshvisual')
                  expect(response).to have_http_status(:unauthorized)
                  expect(response.body).to be_eql('Unauthorized Access')
                end
              end
            end

            it 'should fetch filter data for approval' do
              get :fetch_filter_data, controller_params(version: 'private', type: 'approval', filter_id: 'all_tickets', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket])
              expect(response).to have_http_status(:ok)
              expect(parsed_response['preview_data'].keys).to include('count')
            end
          end
        end
      end
    end

    [:ticket, :problem, :change, :release].each do |module_name|
      it("should return true for #{module_name}") do
        filter_id = set_filter_visibility(@account, @agent, Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], Group.all.first.id)
        dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name.to_sym], filter_id: filter_id }, { module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name.to_sym], filter_id: rand(10) }], 1)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
        es_widget_instance = Dashboard::Widgets::EsWidget.new(dashboard)
        expect(es_widget_instance.send(:ember_enabled?, module_name.to_s)).to be(true)
      end

      it("should return list_url for #{module_name}") do
        filter_id = set_filter_visibility(@account, @agent, Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], Group.all.first.id)
        dashboard = create_dashboard_with_widgets(@agent, 1, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'], [{ module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name.to_sym], filter_id: filter_id }, { module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name.to_sym], filter_id: rand(10) }], 1)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_aggs).and_return(true)
        allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:fetch_views).and_return([1])
        es_widget_instance = Dashboard::Widgets::EsWidget.new(dashboard)
        trend = { module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[module_name], filter_id: '' }
        expect(es_widget_instance.send(:parse_module_url, trend)).to eq(ember_list(module_name))
      end
    end

    def ember_list(module_name)
      if module_name.eql?(:ticket)
        "#{Ember::PathConstants::TICKETS_LIST_PATH}/view/"
      elsif module_name.eql?(:problem)
        "#{Ember::PathConstants::PROBLEMS_LIST_PATH}/view/"
      elsif module_name.eql?(:change)
        "#{Ember::PathConstants::CHANGES_LIST_PATH}/view/"
      elsif module_name.eql?(:release)
        "#{Ember::PathConstants::RELEASES_LIST_PATH}/view/"
      end
    end

    describe 'Dashboard Ticket Views Access Control', account_mode: :msp do
      SINGLE_WIDGET_COUNT = 1

      let(:account) { @account }
      let!(:agent_group) { create_group(account) }

      before do
        account.enable_msp_client_acl!
      end

      after do
        account.clear_msp_client_acl!
      end

      before(:each) do
        setup
        agent.make_current
        account.add_feature(:custom_dashboard)
        account.features.team_dashboard.create
        account.dashboards.destroy_all
        allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
      end

      let(:client1) { create_client(account) }
      let(:client2) { create_client(account) }
      let(:agent_data_role1) { create_role({ role_type: Role::ROLE_TYPES[:data], privilege_list: %w[view_tickets manage_tickets view_dashboard helpdesk_actions] }) }
      let!(:agent) { add_agent(@account, {privilege_list: %w[view_tickets manage_tickets view_dashboard helpdesk_actions], group_id: agent_group.id, role: agent_data_role1.id, user_roles_attributes: [ { role_id: agent_data_role1.id, workspace_id: client1.display_id } ] }) }
      let!(:other_agent) { add_agent(@account, { role: agent_data_role1.id, user_roles_attributes: [ { role_id: agent_data_role1.id, workspace_id: client2.display_id } ] }) }
      let(:group_agent) { add_agent(account) }
      let(:admin_agent) { add_agent(account, { privilege_list: %w[manage_agents helpdesk_actions] }) }

      # Helper methods for creating filters with different visibility settings
      def create_filter_with_visibility(visibility_type, group_or_workspace_id = nil, user_id = nil)
        filter = Helpdesk::Filters::CustomTicketFilter.deserialize_from_params({
          filter_name: Faker::Name.name,
          data_hash: [
            { condition: 'created_at', operator: 'is_greater_than', type: 'default', value: 'six_months' }
          ],
          wf_model: 'Helpdesk::Ticket'
        })

        filter.account_id = account.id
        filter.workspace_id = client1.display_id

        visibility_hash = {
          visibility: visibility_type,
          user_id: user_id || agent.id
        }

        # For workspace_agents and multi_workspace_agents, set workspace_id
        # For group_agents, set group_id
        if [Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents],
            Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:multi_workspace_agents]].include?(visibility_type)
          visibility_hash[:workspace_id] = group_or_workspace_id
        elsif visibility_type == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents]
          visibility_hash[:group_id] = group_or_workspace_id
        end

        filter.visibility = visibility_hash
        filter.save!
        filter
      end

      def create_dashboard_with_ticket_view_widget(agent, filter_id, dashboard_visibility = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me])
        create_dashboard_with_widgets(
          agent,
          SINGLE_WIDGET_COUNT,
          Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'],
          [{
            module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket],
            filter_id: filter_id
          }],
          dashboard_visibility
        )
      end

      def expect_widget_accessible(response_body, widget_index = 0)
        expect(response_body['widgets'][widget_index]['widget_data']).not_to have_key('error')
        expect(response_body['widgets'][widget_index]['widget_data']).not_to have_key('warning')
      end

      def expect_widget_inaccessible(response_body, widget_index = 0)
        expect(response_body['widgets'][widget_index]['widget_data']['error']).to eq('widget_error')
      end

      def expect_widget_warning(response_body, warning_message, widget_index = 0)
        expect(response_body['widgets'][widget_index]['widget_data']['warning']).to eq(warning_message)
      end

      context 'Dashboard widget preview' do
        context 'when previewing widget with restricted ticket view' do
          let!(:only_me_filter) { create_filter_with_visibility(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me], nil, agent.id) }
          let!(:all_agents_filter) { create_filter_with_visibility(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], nil, agent.id) }
          let!(:group_agents_filter) { create_filter_with_visibility(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], agent_group.id, agent.id) }
          let!(:workspace_agents_filter) { create_filter_with_visibility(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents], client1.display_id, agent.id) }
          let!(:multi_workspace_agents_filter) { create_filter_with_visibility(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:multi_workspace_agents], client1.display_id, agent.id) }

          before(:each) do
            [agent, other_agent].each do |user|
              key = Helpdesk::Filters::CustomTicketFilter.user_ticket_filters_memcache_key(user, account)
              MemcacheKeys.delete_from_cache(key)
            end
          end

          context 'logged in as user' do
            before(:each) do
              login_as(agent)
            end

            it 'allows filter creator to preview widget data' do
              get :widget_data_preview, controller_params(
                version: 'private',
                type: 'scorecard',
                module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket]
              )

              expect(response).to have_http_status(:ok)
              filter_ids = parsed_response['filters'].map { |f| f['id'] }

              # Agent has access to client1 workspace and is in agent_group, so should see all accessible filters
              expect(filter_ids).to include(only_me_filter.id)
              expect(filter_ids).to include(all_agents_filter.id)
              expect(filter_ids).to include(group_agents_filter.id)
              # Agent has user_roles for client1.display_id, so should see workspace_agents and multi_workspace_agents filters
              expect(filter_ids).to include(workspace_agents_filter.id)
              expect(filter_ids).to include(multi_workspace_agents_filter.id)
            end
          end

          context 'logged in as other agent' do
            before(:each) do
              login_as(other_agent)
            end

            it 'allows other agents to preview widget data (preview level access control not enforced)' do
              get :widget_data_preview, controller_params(
                version: 'private',
                type: 'scorecard',
                module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket]
              )

              expect(response).to have_http_status(:ok)
              filter_ids = parsed_response['filters'].map { |f| f['id'] }

              expect(filter_ids).not_to include(only_me_filter.id)
              expect(filter_ids).to include(all_agents_filter.id)
              expect(filter_ids).not_to include(group_agents_filter.id)
              expect(filter_ids).not_to include(workspace_agents_filter.id)
              expect(filter_ids).not_to include(multi_workspace_agents_filter.id)
            end
          end
        end

        context 'when previewing widget with group-restricted ticket view' do
          let!(:group_filter) { create_filter_with_visibility(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], agent_group.id) }

          it 'allows group members to preview widget data' do
            login_as(group_agent)
            # Mock my_ticket_filters to include the filter for group members
            allow_any_instance_of(ActiveRecord::Associations::HasManyAssociation).to receive(:my_ticket_filters).and_return([group_filter])

            get :widget_data_preview, controller_params(
              version: 'private',
              type: 'scorecard',
              filter_id: group_filter.id
            )

            expect(response).to have_http_status(:ok)
          end

          it 'allows non-group members to preview widget data (preview level access control not enforced)' do
            login_as(other_agent)

            get :widget_data_preview, controller_params(
              version: 'private',
              type: 'scorecard',
              filter_id: group_filter.id
            )

            expect(response).to have_http_status(:ok)
          end
        end
      end

      context 'Agent editing dashboard' do
        context 'when ticket view has "Only Me" visibility' do
          let!(:only_me_filter) { create_filter_with_visibility(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]) }
          let!(:dashboard) { create_dashboard_with_ticket_view_widget(agent, only_me_filter.id) }
          context 'accessible cases' do
            before(:each) do
              allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:es_widget_view_access?).and_return(true)
            end

            it 'allows the filter creator to see the widget data' do
              get :widgets_data, controller_params(
                id: dashboard.db_record.id,
                version: 'private',
                type: 'es_widget'
              )
              expect(response).to have_http_status(:ok)
              expect_widget_accessible(parsed_response)
            end

            it 'allows admin to see the widget data' do
              login_as(admin_agent)
              get :widgets_data, controller_params(
                id: dashboard.db_record.id,
                version: 'private',
                type: 'es_widget'
              )
              expect(response).to have_http_status(:ok)
              expect_widget_accessible(parsed_response)
            end
          end

          context 'inaccessible cases' do
            it 'denies access to other agents' do
              login_as(other_agent)
              get :widgets_data, controller_params(
                id: dashboard.db_record.id,
                version: 'private',
                type: 'es_widget'
              )
              expect(response).to have_http_status(:ok)
              expect_widget_inaccessible(parsed_response)
            end
          end
        end

        context 'when ticket view has "All Agents" visibility' do
          let!(:all_agents_filter) { create_filter_with_visibility(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]) }
          let!(:dashboard) { create_dashboard_with_ticket_view_widget(agent, all_agents_filter.id) }

          before(:each) do
            allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:es_widget_view_access?).and_return(true)
            login_as(other_agent)
          end

          it 'allows any agent to see the widget data' do
            get :widgets_data, controller_params(
              id: dashboard.db_record.id,
              version: 'private',
              type: 'es_widget'
            )

            expect(response).to have_http_status(:ok)
            expect_widget_accessible(parsed_response)
          end

          it 'allows the filter creator to see the widget data' do
            get :widgets_data, controller_params(
              id: dashboard.db_record.id,
              version: 'private',
              type: 'es_widget'
            )

            expect(response).to have_http_status(:ok)
            expect_widget_accessible(parsed_response)
          end
        end

        context 'when ticket view has "Group Agents" visibility' do
          let!(:group_filter) { create_filter_with_visibility(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], agent_group.id) }
          let!(:dashboard) { create_dashboard_with_ticket_view_widget(agent, group_filter.id) }

          context 'accessible cases' do
            before(:each) do
              allow_any_instance_of(Dashboard::Widgets::EsWidget).to receive(:es_widget_view_access?).and_return(true)
              login_as(group_agent)
            end

            it 'allows agents in the same group to see the widget data' do
              get :widgets_data, controller_params(
                id: dashboard.db_record.id,
                version: 'private',
                type: 'es_widget'
              )

              expect(response).to have_http_status(:ok)
              expect_widget_accessible(parsed_response)
            end

            it 'allows the filter creator to see the widget data' do
              get :widgets_data, controller_params(
                id: dashboard.db_record.id,
                version: 'private',
                type: 'es_widget'
              )

              expect(response).to have_http_status(:ok)
              expect_widget_accessible(parsed_response)
            end
          end

          context 'inaccessible cases' do
            before(:each) do
              login_as(other_agent)
            end
            it 'denies access to agents not in the group' do
              get :widgets_data, controller_params(
                id: dashboard.db_record.id,
                version: 'private',
                type: 'es_widget'
              )

              expect(response).to have_http_status(:ok)
              expect_widget_inaccessible(parsed_response)
            end
          end
        end
      end

      context 'Admin editing shared dashboard' do
        context 'when dashboard is shared with "All Agents" and contains restricted views' do
          let!(:only_me_filter) { create_filter_with_visibility(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me], nil, admin_agent.id) }
          let!(:shared_dashboard) { create_dashboard_with_ticket_view_widget(admin_agent, only_me_filter.id, Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]) }

          it 'shows warning message to admin about restricted view access' do
            get :widgets_data, controller_params(
              id: shared_dashboard.db_record.id,
              version: 'private',
              type: 'es_widget',
              visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]
            )

            expect(response).to have_http_status(:ok)
            expect_widget_warning(parsed_response, "Widget's data will be available only to #{admin_agent.name}")
          end

          it 'shows error to non-admin agents trying to access restricted view' do
            login_as(other_agent)
            get :widgets_data, controller_params(
              id: shared_dashboard.db_record.id,
              version: 'private',
              type: 'es_widget',
              visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]
            )

            expect(response).to have_http_status(:ok)
            expect_widget_inaccessible(parsed_response)
          end
        end

        context 'when dashboard is shared with "Group Agents" and contains cross-group views' do
          let(:another_group) { create_group(@account) }
          let!(:cross_group_filter) { create_filter_with_visibility(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], another_group.id, admin_agent.id) }
          let!(:shared_dashboard) { create_dashboard_with_ticket_view_widget(admin_agent, cross_group_filter.id, Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents]) }

          it 'shows warning message to admin about cross-group access' do
            get :widgets_data, controller_params(
              id: shared_dashboard.db_record.id,
              version: 'private',
              type: 'es_widget',
              visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]
            )

            expect(response).to have_http_status(:ok)
            expect_widget_warning(parsed_response, "Widget's data will be available only to #{another_group.name}'s Agents")
          end
        end
      end

      context 'Multiple widgets with different access levels' do
        let!(:public_filter) { create_filter_with_visibility(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]) }
        let!(:private_filter) { create_filter_with_visibility(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]) }

        let!(:mixed_dashboard) do
          # Create a simple dashboard first
          create_dashboard_with_widgets(
            agent,
            SINGLE_WIDGET_COUNT,
            Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'],
            [{
              module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket],
              filter_id: public_filter.id
            }]
          )
        end
      end

      context 'Edge cases and error handling' do
        it 'handles non-existent filter gracefully' do
          dashboard = create_dashboard_with_ticket_view_widget(agent, 99999) # Non-existent filter ID
          get :widgets_data, controller_params(
            id: dashboard.db_record.id,
            version: 'private',
            type: 'es_widget'
          )

          expect(response).to have_http_status(:ok)
          expect_widget_inaccessible(parsed_response)
        end

        it 'handles inactive widgets properly' do
          filter = create_filter_with_visibility(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
          dashboard = create_dashboard_with_ticket_view_widget(agent, filter.id)

          # Make widget inactive
          widget = dashboard.db_record.widgets.first
          widget.update!(active: false)

          get :widgets_data, controller_params(
            id: dashboard.db_record.id,
            version: 'private',
            type: 'es_widget'
          )

          expect(response).to have_http_status(:ok)
          expect(parsed_response['widgets'][0]['widget_data']['error']).to eq('widget_inaccessible')
        end
      end
    end
    describe 'Task Widget Creation and Data Preview' do
      let!(:task_filter) { create_task_filter(filter_name: 'My Tasks', query_hash: default_task_filter_query_params, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]) }

      before do
        mod = :ticket
        @account.ticket_task_form.destroy if @account.ticket_task_form
        it_task_form = @account.send("build_#{mod}_task_form", name: "#{mod.to_s.titleize} Task Form".freeze, fields: FormService::ItTaskFields.get_default_fields)
        it_task_form.save!
      end

      context 'when itsm_task_search? is true' do
        before do
          allow_any_instance_of(Account).to receive(:itsm_task_search?).and_return(true)
          allow(Task::Filters::CustomTaskFilter).to receive(:my_task_filters).and_return(@account.task_custom_filters)
        end

        describe 'Widget Creation' do
          it 'not creates dashboard with task scorecard widget with invalid filter id' do
            dashboard_attributes = { name: 'Test Dashboard', widgets: ([{ name: 'My Tasks', type: 0, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:task], width: 1, height: 1, x: 0, y: 0, config_data: ({ filter_id: 9999, sub_filter_id: 1 }) }]), visibility: { visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] } }
            post :create, controller_params(wrap_cname(dashboard_attributes).merge(version: 'private'), false)
            expect(response).to have_http_status(:bad_request)
          end

          it 'creates dashboard with task scorecard widget with default filter id' do
            dashboard_attributes = { name: 'Test Dashboard', widgets: ([{ name: 'My Tasks', type: 0, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:task], width: 1, height: 1, x: 0, y: 0, config_data: ({ filter_id: 'my_tasks', sub_filter_id: 1 }) }]), visibility: { visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] } }
            post :create, controller_params(wrap_cname(dashboard_attributes).merge(version: 'private'), false)
            expect(response).to have_http_status(:created)
            created_dashboard = Dashboard::Board.last
            expect(created_dashboard.widgets.count).to eq(1)
            widget = created_dashboard.widgets.first
            expect(widget.module_type).to eq(Dashboard::Constants::MODULE_NAME_VS_TYPE[:task])
            expect(widget.widget_type).to eq(Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'])
            expect(widget.filter_id).to eq('my_tasks')
          end

          it ' should not creates dashboard with task barchart widget with invalid category' do
            dashboard_attributes = { name: 'Test Dashboard', widgets: ([{ name: 'Tasks by Status', type: 1, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:task], width: 2, height: 3, x: 0, y: 0, config_data: ({ filter_id: 'my_tasks', category: 'invalid_category' }) }]), visibility: { visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] } }

            post :create, controller_params(wrap_cname(dashboard_attributes).merge(version: 'private'), false)
            expect(response).to have_http_status(:bad_request)
          end

          it 'creates dashboard with task barchart widget with default filter id' do

            dashboard_attributes = { name: 'Test Dashboard', widgets: ([{ name: 'Tasks by Status', type: 1, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:task], width: 2, height: 3, x: 0, y: 0, config_data: ({ filter_id: 'my_tasks', category: 'owner_id' }) }]), visibility: { visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] } }

            post :create, controller_params(wrap_cname(dashboard_attributes).merge(version: 'private'), false)
            expect(response).to have_http_status(:created)
            created_dashboard = Dashboard::Board.last
            widget = created_dashboard.widgets.first
            expect(widget.module_type).to eq(Dashboard::Constants::MODULE_NAME_VS_TYPE[:task])
            expect(widget.widget_type).to eq(Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['barchart'])
            expect(widget.config_data[:category]).to eq('owner_id')
          end

          it 'creates dashboard with task barchart widget with custom filter id' do

            dashboard_attributes = { name: 'Test Dashboard', widgets: ([{ name: 'Tasks by Status', type: 1, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:task], width: 2, height: 3, x: 0, y: 0, config_data: ({ filter_id: task_filter.id, category: 'owner_id' }) }]), visibility: { visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] } }

            post :create, controller_params(wrap_cname(dashboard_attributes).merge(version: 'private'), false)
            expect(response).to have_http_status(:created)
            created_dashboard = Dashboard::Board.last
            widget = created_dashboard.widgets.first
            expect(widget.module_type).to eq(Dashboard::Constants::MODULE_NAME_VS_TYPE[:task])
            expect(widget.widget_type).to eq(Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['barchart'])
            expect(widget.config_data[:category]).to eq('owner_id')
          end

          it 'creates dashboard with task barchart widget with all ticket tasks filter id' do

            dashboard_attributes = { name: 'Test Dashboard', widgets: ([{ name: 'Tasks by Status', type: 1, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:task], width: 2, height: 3, x: 0, y: 0, config_data: ({ filter_id: 'all_ticket_tasks', category: 'owner_id' }) }]), visibility: { visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] } }

            post :create, controller_params(wrap_cname(dashboard_attributes).merge(version: 'private'), false)
            expect(response).to have_http_status(:created)
            created_dashboard = Dashboard::Board.last
            widget = created_dashboard.widgets.first
            expect(widget.module_type).to eq(Dashboard::Constants::MODULE_NAME_VS_TYPE[:task])
            expect(widget.widget_type).to eq(Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['barchart'])
            expect(widget.config_data[:category]).to eq('owner_id')
          end

          it 'creates dashboard with task piechart widget with default filter id' do

            dashboard_attributes = { name: 'Test Dashboard', widgets: ([{ name: 'Tasks by Status', type: 5, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:task], width: 2, height: 3, x: 0, y: 0, config_data: ({ filter_id: 'my_tasks', category: 'owner_id' }) }]), visibility: { visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] } }

            post :create, controller_params(wrap_cname(dashboard_attributes).merge(version: 'private'), false)
            expect(response).to have_http_status(:created)
            created_dashboard = Dashboard::Board.last
            widget = created_dashboard.widgets.first
            expect(widget.module_type).to eq(Dashboard::Constants::MODULE_NAME_VS_TYPE[:task])
            expect(widget.widget_type).to eq(Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['piechart'])
            expect(widget.config_data[:category]).to eq('owner_id')
          end
        end

        describe 'Widget Data Preview' do
          it 'returns filters and sub_filters for task scorecard' do
            get(:widget_data_preview, controller_params(version: 'private', type: 'scorecard', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:task], filter_id: task_filter.id))
            expect(response).to have_http_status(:ok)
            json_response = JSON.parse(response.body)
            expect(json_response['filters']).to be_an(Array)
            expect(json_response['sub_filters']).to be_an(Array)
          end

          it 'returns filters and category for task barchart' do
            get(:widget_data_preview, controller_params(version: 'private', type: 'barchart', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:task], filter_id: task_filter.id))
            expect(response).to have_http_status(:ok)
            json_response = JSON.parse(response.body)
            expect(json_response['filters']).to be_an(Array)
            expect(json_response['category']).to be_an(Array)
          end

          it 'returns default mytasks filters and sub_filters for task scorecard when itsm_task_search is disabled' do
            allow_any_instance_of(Account).to receive(:itsm_task_search?).and_return(false)
            get(:widget_data_preview, controller_params(version: 'private', type: 'scorecard', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:task], filter_id: 'mytasks'))
            expect(response).to have_http_status(:ok)
            json_response = JSON.parse(response.body)
            expect(json_response['filters']).to be_an(Array)
            expect(json_response['sub_filters']).to be_an(Array)
            expect(json_response['filters'].length).to eq(1)
            expect(json_response['filters'][0]['id']).to eq('mytasks')
          end

        end

        describe 'Widget Preview Data' do
          it 'returns preview data for task scorecard' do
            count_result = {
              'total' => 25,
              'results' => [
                { 'value' => '1', 'count' => 10 },
                { 'value' => '2', 'count' => 15 }
              ]
            }
            allow_any_instance_of(Dashboard::Widgets::SearchServiceTrendCount).to receive(:fetch_count).and_return(count_result)

            get(:fetch_filter_data, controller_params(version: 'private', type: 'scorecard', filter_id: task_filter.id, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:task]))
            expect(response).to have_http_status(:ok)
            json_response = JSON.parse(response.body)
            expect(json_response['preview_data']).to be_present
          end

          it 'returns preview data for task barchart' do
            count_result = {
              'total' => 25,
              'results' => [
                { 'value' => '1', 'count' => 10 },
                { 'value' => '2', 'count' => 15 }
              ]
            }
            allow_any_instance_of(Dashboard::Widgets::SearchServiceTrendCount).to receive(:fetch_count).and_return(count_result)

            get(:fetch_filter_data, controller_params(version: 'private', type: 'barchart', filter_id: task_filter.id, category: 'status', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:task]))
            expect(response).to have_http_status(:ok)
            json_response = JSON.parse(response.body)
            expect(json_response['preview_data']).to be_present
            expect(json_response['preview_data']['category_type']).to eq('status')
          end

          it 'returns preview data for task barchart with custom dropdown field' do
            # Create a custom dropdown field for task form
            task_form = @account.ticket_task_form
            field_options = {
              id: SecureRandom.hex(18),
              label: 'Custom Dropdown',
              placeholder: '',
              account_id: @account.id,
              form_id: task_form.id,
              default: false,
              required: false,
              type: Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
              name: 'cf_custom_dropdown',
              column_name: 'task_ff_dropdown_1',
              position: task_form.fields.length + 1,
              field_options: {},
              choices: [
                { id: '1', value: 'Option 1', position: 1 },
                { id: '2', value: 'Option 2', position: 2 }
              ]
            }
            custom_field = Itil::ItTaskFormField.new(field_options)
            task_form.fields.push(custom_field)
            task_form.save!

            # Clear cache to ensure the new field is available
            @account.clear_task_fields_from_cache(:ticket)

            count_result = {
              'total' => 25,
              'results' => [
                { 'value' => '1', 'count' => 10 },
                { 'value' => '2', 'count' => 15 }
              ]
            }
            allow_any_instance_of(Dashboard::Widgets::SearchServiceTrendCount).to receive(:fetch_count).and_return(count_result)
            get(:fetch_filter_data, controller_params(version: 'private', type: 'barchart', filter_id: 'all_ticket_tasks', category: 'cf_custom_dropdown', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:task]))
            expect(response).to have_http_status(:ok)
            json_response = JSON.parse(response.body)
            expect(json_response['preview_data']).to be_present
            expect(json_response['preview_data']['category_type']).to eq('cf_custom_dropdown')
          end
        end
      end

      context 'when itsm_task_search? is false' do
        before do
          allow_any_instance_of(Account).to receive(:itsm_task_search?).and_return(false)
        end

        it 'uses default task filters for widget creation' do
          dashboard_attributes = { name: 'Test Dashboard', widgets: ([{ name: 'My Tasks', type: 0, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:task], width: 1, height: 1, x: 0, y: 0, config_data: ({ filter_id: 'mytasks', sub_filter_id: 1 }) }]), visibility: { visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] } }

          post :create, controller_params(wrap_cname(dashboard_attributes).merge(version: 'private'), false)
          expect(response).to have_http_status(:created)
          created_dashboard = Dashboard::Board.last
          widget = created_dashboard.widgets.first
          expect(widget.filter_id).to eq('mytasks')
        end
      end

      describe 'GET #fetch_task_parent_module_data' do
        before do
          allow_any_instance_of(Account).to receive(:itsm_task_search?).and_return(true)
        end

        context 'when filter_id is present' do
          context 'with default filter (all_ticket_tasks)' do
            it 'returns categories for ticket parent module' do
              get(:fetch_task_parent_module_data, controller_params(version: 'private', filter_id: 'all_ticket_tasks'))
              expect(response).to have_http_status(:ok)
              json_response = JSON.parse(response.body)
              expect(json_response['category']).to be_an(Array)
              expect(json_response['category'].length).to be >= 0
            end
          end

          context 'with custom filter' do
            it 'returns categories based on filter parent module' do
              ticket_task_filter = create_task_filter(filter_name: 'Ticket Tasks', query_hash: default_task_filter_query_params(taskable_type: Task::FilterConstants::TASK_PARENT_MAPPING_KEY_BY_ID[:ticket]), visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
              allow(controller).to receive(:fetch_task_parent_module_dropdown_fields).with(:ticket).and_return([
                { value: 'status', name: 'Status' },
                { value: 'parent_status', name: 'Parent Status' },
                { value: 'cf_dropdown', name: 'Dropdown' }
              ])

              get(:fetch_task_parent_module_data, controller_params(version: 'private', filter_id: ticket_task_filter.id))
              expect(response).to have_http_status(:ok)
              json_response = JSON.parse(response.body)
              expect(json_response['category']).to be_an(Array)
              expect(json_response['category'].any? { |c| c['value'] == 'status' }).to be true
            end
          end

          context 'when filter is not found' do
            it 'returns empty array' do
              get(:fetch_task_parent_module_data, controller_params(version: 'private', filter_id: 99999))
              expect(response).to have_http_status(:ok)
              json_response = JSON.parse(response.body)
              expect(json_response['category']).to eq([])
            end
          end
        end

        context 'when filter_id is not present' do
          it 'returns empty array' do
            get(:fetch_task_parent_module_data, controller_params(version: 'private'))
            expect(response).to have_http_status(:ok)
            json_response = JSON.parse(response.body)
            expect(json_response['category']).to eq(nil)
          end
        end
      end
    end
    describe 'Integration Tests for Journey Activity Widgets' do
      context '#Validate creating a new dashboard' do
        it 'creates dashboard with a journey activity view widget TC-61802949' do
          @account.features.journeys.create unless @account.features_included?(:journeys)
          @account.enable_esm_jr_activity_dashboard!
          @account.enable_esm_jnys_activity_list!

          all_activities_filter = Dashboard::Services::Journey
            .new(current_account: Account.current, current_user: User.current)
            .default_journey_filters
            .find { |filter| filter[:sub_module_type] == Dashboard::Constants::JOURNEY_ACTIVITY_TYPE }

          dashboard_attributes = {
            name: 'Journey Dashboard',
            widgets: ([
              {
                name: 'Journey Activity Widget',
                type: Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'],
                module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:journey],
                width: 1,
                height: 1,
                x: 0,
                y: 0,
                config_data: ({ filter_id: all_activities_filter[:id], sub_module_type: Dashboard::Constants::JOURNEY_ACTIVITY_TYPE })
              }
            ]),
            visibility: { visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }
          }

          post :create, controller_params(wrap_cname(dashboard_attributes).merge(version: 'private'), false)
          expect(response).to have_http_status(:created)

          created_dashboard = Dashboard::Board.last
          # Verifying Dashboard Name
          expect(created_dashboard.name).to eq(dashboard_attributes[:name])
          expect(created_dashboard.widgets.count).to eq(1)
          widget = created_dashboard.widgets.first
          expect(widget).to be_present
          # Verifying Widget Name
          expect(widget.name).to eq(dashboard_attributes[:widgets][0][:name])
          # Verifying Widget Filter ID
          expect(widget.filter_id).to eq(all_activities_filter[:id])
          # Verifying Widget Module Type
          expect(widget.module_type).to eq(Dashboard::Constants::MODULE_NAME_VS_TYPE[:journey])
          # Verifying Widget Sub Module Type
          expect(widget.config_data[:sub_module_type]).to eq(Dashboard::Constants::JOURNEY_ACTIVITY_TYPE)
        ensure
          @account.clear_esm_jr_activity_dashboard!
          @account.clear_esm_jnys_activity_list!
          @account.features.journeys.destroy if @account.features_included?(:journeys)
        end
      end
      context '#Verify default widgets display on dashboard load' do
        it 'seeds activity widgets when activity dashboard flag is enabled TC-61802950' do
          @account.features.journeys.create unless @account.features_included?(:journeys)
          @account.enable_esm_jnys_activity_list!
          @account.enable_esm_jr_activity_dashboard!

          new_agent = add_agent(@account, { group_id: @agent.agent_groups.first.group_id })
          login_as(new_agent)

          get(:show, controller_params({ version: 'private' }, false))
          expect(response).to have_http_status(:ok)

          dashboard = new_agent.agent.default_dashboard
          expect(dashboard).to be_present

          expected_widgets = WorkspaceStrategies::Helpers::Dashboard.fetch(:journey_request_activities_widgets)
          expected_widgets.each do |expected|
            match = dashboard.widgets.find do |widget|
              widget.widget_type == expected[:widget_type] &&
                widget.module_type == expected[:module_type] &&
                widget.filter_id == expected[:filter_id] &&
                widget.config_data[:sub_module_type] == expected[:sub_module_type]
            end
            # Verifying Default Activity Widget is present in flag enabled case
            expect(match).to be_present
          end
        ensure
          @account.clear_esm_jr_activity_dashboard!
          @account.features.journeys.destroy if @account.features_included?(:journeys)
        end

        it 'does not seed activity widgets when activity dashboard flag is disabled' do
          @account.features.journeys.create unless @account.features_included?(:journeys)

          new_agent = add_agent(@account, { group_id: @agent.agent_groups.first.group_id })
          login_as(new_agent)

          get(:show, controller_params({ version: 'private' }, false))
          expect(response).to have_http_status(:ok)

          dashboard = new_agent.agent.default_dashboard
          expect(dashboard).to be_present
          # Verifying Default Activity Widget is not present in flag less case
          expect(dashboard.widgets.any? { |widget| widget.config_data[:sub_module_type] == Dashboard::Constants::JOURNEY_ACTIVITY_TYPE }).to eq(false)
        ensure
          @account.features.journeys.destroy if @account.features_included?(:journeys)
        end
      end

      context '#Verify default views are visible under Jounreys in Score card, Bar chart, Donut chart' do
        it('without activity flags shows only journey defaults') do
          @account.features.journeys.create unless @account.features_included?(:journeys)

          get(:widget_data_preview, controller_params(version: 'private', type: 'barchart', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:journey]))
          assert_response(200)

          response_filters = JSON.parse(response.body)['filters']
          response_category = JSON.parse(response.body)['category']
          expected_filters = Dashboard::Services::Journey.new(current_account: Account.current, current_user: User.current).default_journey_filters

          expected_filters.each do |expected|
            match = response_filters.find { |filter| filter['id'].to_s == expected[:id].to_s }
            expect(match).to be_present
            expect(match['name']).to eq(expected[:name])
            expect(match['default']).to eq(expected[:default])
          end
          # In flag less case Only journey Default filters should be present.
          expect(response_filters.any? { |filter| filter['sub_module_type'].present? }).to eq(false)
          expect(response_category.any? { |category| category['options'].present? }).to eq(false)
        ensure
          @account.features.journeys.destroy if @account.features_included?(:journeys)
        end

        it('with activity flags includes activity defaults TC-61802951') do
          @account.features.journeys.create unless @account.features_included?(:journeys)
          @account.enable_esm_jr_activity_dashboard!
          @account.enable_esm_jnys_activity_list!

          get(:widget_data_preview, controller_params(version: 'private', type: 'barchart', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:journey]))
          assert_response(200)

          response_filters = JSON.parse(response.body)['filters']
          response_category = JSON.parse(response.body)['category']
          expected_filters = Dashboard::Services::Journey.new(current_account: Account.current, current_user: User.current).default_journey_filters
          expected_category = {}
          expected_category['column_name'] = 'journeyrequest.status'

          expected_filters.each do |expected|
            match = response_filters.find { |filter| filter['id'].to_s == expected[:id].to_s }
            expect(match).to be_present
          end

          expect(response_filters.any? { |filter| filter['sub_module_type'] == Dashboard::Constants::JOURNEY_ACTIVITY_TYPE }).to eq(true)
          expect(response_category.any? { |category| category['options'] == expected_category }).to eq(true)
        ensure
          @account.clear_esm_jr_activity_dashboard!
          @account.clear_esm_jnys_activity_list!
          @account.features.journeys.destroy if @account.features_included?(:journeys)
        end
      end
    end
    describe 'Activity widgets unit test cases' do
      it 'sets sub_module_type for journey activity views in widget_configuration_data_for_modules' do
        @account.features.journeys.create unless @account.features_included?(:journeys)
        @account.enable_esm_jr_activity_dashboard!
        @account.enable_esm_jnys_activity_list!

        activity_view = ListView::Models::BaseFilter.new(Dashboard::Constants::JOURNEY_ACTIVITY_TYPE)
        activity_view.account = @account
        activity_view.user = @agent
        activity_view.name = 'Activity View'
        activity_view.visibility = { visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] }
        activity_view.save!

        get :widget_data_preview, params: controller_params(version: 'private', type: 'scorecard', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:journey])[:params]
        assert_response 200

        filters = assigns(:filters)
        activity_filter = filters.find { |filter| filter[:id] == activity_view.id }

        expect(activity_filter[:sub_module_type]).to eq(Dashboard::Constants::JOURNEY_ACTIVITY_TYPE)
      ensure
        @account.clear_esm_jr_activity_dashboard!
        @account.clear_esm_jnys_activity_list!
        @account.features.journeys.destroy if @account.features_included?(:journeys)
      end
    end
  end
end
