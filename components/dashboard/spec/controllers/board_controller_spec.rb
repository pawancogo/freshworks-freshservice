# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Dashboard::BoardController, type: :controller, v2_controller: true do
  routes { Dashboard::Engine.routes }
  include WorkspaceHelper
  include RolesHelper
  include GroupHelper
  before { setup }

  def setup
    super
    @account.reload
    @agent.make_current
  end

  context 'ESM enabled cases for widget preview' do
    before_all do
      @account.reload
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
      @primary_ws.make_current
    end

    it 'excludes onboarding/offboarding widgets when feature not enabled' do
      @account.reload.features.employee_onboarding.destroy if @account.reload.features_included?(:employee_onboarding)
      @account.reload.features.offboarding.destroy if @account.reload.features_included?(:offboarding)
      allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
      get(:widgets_data, controller_params(version: 'private', type: 'scorecard'))
      assert_response(200)
      body = JSON.parse(response.body)
      expect(body).to have_key('widgets')
      expect(body['widgets']).to be_an(Array)
      module_types = body['widgets'].filter_map { |w| w.dig('widget_data', 'module_type') }
      expect(module_types).not_to include('onboardings', 'offboardings')
    end

    it 'includes onboarding widget when employee_onboarding feature is enabled' do
      @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
      @account.reload.features.offboarding.create unless @account.reload.features_included?(:offboarding)

      allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
      get(:widgets_data, controller_params(version: 'private', type: 'scorecard'))
      assert_response(200)
      body = JSON.parse(response.body)
      expect(body).to have_key('widgets')
      expect(body['widgets']).to be_an(Array)
      module_types = body['widgets'].filter_map { |w| w.dig('widget_data', 'module_type') }
      expect(module_types).to include('onboardings', 'offboardings')
    end

    it 'should get the group data for avg_resolution - widget' do
      allow_any_instance_of(WorkspacePrivilege).to receive(:send_agent_addition_or_removal_email).and_return(true)
      view_ticket_role = create_role({ name: 'view_ticket_role', privilege_list: [:manage_tickets] })
      privileged_group = create_group(@account, workspace_id: @primary_ws.display_id)
      roles = [{role_id: view_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: privileged_group.id}]
      user = add_agent(@account, { member_of: [privileged_group.id], user_roles_attributes: roles })
      role_hash = {role_id: view_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN_SYM[:specified_groups], group_id: privileged_group.id, workspace_id: @primary_ws.display_id}
      RoleAssignmentService::Create.new({role_hash: role_hash, user_obj: user}).call
      user.workspace_privileges.create(workspace_id: @primary_ws.display_id)
      user.make_current
      allow_any_instance_of(User).to receive(:privileged_workspaces_groups_by_scope).and_return(user.privileged_workspaces_groups_by_scope(:tickets, :manage_tickets))
      get :widget_data_preview, params: controller_params(version: 'private', type: 'avg_resolution', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other])[:params]
      assert_response 200
      JSON.parse(response.body)['groups'][1]['value'].should be_eql(privileged_group.id)
    ensure
      user.destroy!
    end

    it 'should get widgets_data_preview for barchart' do
      get :fetch_filter_data, params: controller_params(version: 'private', type: 'barchart', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket], filter_id: rand(1..4))[:params]
      assert_response 200
      JSON(response.body)['preview_data']['count'].zero?.should be_truthy
    end
  end

  describe 'BoardConcern coverage' do
    it 'includes journey widgets during seed_dashboard when journeys feature is enabled' do
      # Ensure default dashboard is absent so scoper triggers seed_dashboard
      agent_double = double('Agent')
      allow_any_instance_of(User).to receive(:agent).and_return(agent_double)
      allow(agent_double).to receive(:default_dashboard).and_return(nil)
      allow(agent_double).to receive(:occasional).and_return(false)
      allow(agent_double).to receive(:business_agent?).and_return(false)

      # Ensure current account reference is the same object we stub
      allow(Account).to receive(:current).and_return(@account)

      # Enable journeys feature flags on current account
      allow(@account).to receive(:journeys_enabled?).and_return(true)

      # Return a sentinel journey widget and expect it to be included
      sentinel_journey_widgets = [{ name: 'sentinel_journey', width: 1, height: 1, x: 0, y: 0, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], filter_id: nil, widget_type: Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME['scorecard'] }]
      allow(WorkspaceStrategies::Helpers::Dashboard).to receive(:fetch).and_call_original
      allow(WorkspaceStrategies::Helpers::Dashboard).to receive(:fetch).with(:journey_widgets).and_return(sentinel_journey_widgets)

      expect(agent_double).to receive(:create_default_dashboard!).with(hash_including(widgets_attributes: include(*sentinel_journey_widgets))).and_return(double('Board', is_shared: false))

      # Trigger any action that invokes load_object → scoper → seed_dashboard
      get :widget_data_preview, params: controller_params(version: 'private', type: 'barchart', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket])[:params]
      assert_response 200
    end

    it 'uses journey filter scoper for journey module' do
      # Ensure current account reference is the same object we stub
      allow(Account).to receive(:current).and_return(@account)

      # Stub journey filters service
      service = double('JourneyFiltersService')
      allow(@account).to receive(:safe_send).with(:custom_journey_request_filters).and_return(service)
      sample_filters = [OpenStruct.new(id: 11, name: 'My Journey Filter', workspace_id: Workspace.primary_workspace_display_id, data: { advanced_data_hash: nil })]
      allow(service).to receive(:my_journey_request_filters).and_return(sample_filters)

      get :widget_data_preview, params: controller_params(version: 'private', type: 'barchart', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:journey])[:params]
      assert_response 200
      body = JSON.parse(response.body)
      ids = body['filters'].map { |f| f['id'] }
      ids.should include(11)
    end

    context 'category_scoper_for_onbofb_jrny' do
      it 'returns onboarding/offboarding categories for onboarding module' do
        @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
        get :widget_data_preview, params: controller_params(version: 'private', type: 'barchart', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:onboarding])[:params]
        assert_response 200
        body = JSON.parse(response.body)
        values = body['category'].map { |c| c['value'] }
        values.should include('requester_id')
        values.should include('status')
      end

      it 'returns journey categories for journey module' do
        get :widget_data_preview, params: controller_params(version: 'private', type: 'barchart', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:journey])[:params]
        assert_response 200
        body = JSON.parse(response.body)
        values = body['category'].map { |c| c['value'] }
        %w[status type requester_id owner_id].each { |v| values.should include(v) }
      end
    end
  end

  describe 'BoardController default_filters and journey?' do
    it 'calls Journeys::Filter.default_views for journey module' do
      allow(Account).to receive(:current).and_return(@account)
      expect(Journeys::Filter).to receive(:default_views).at_least(:once).and_call_original
      get :widget_data_preview, params: controller_params(version: 'private', type: 'barchart', module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:journey])[:params]
      assert_response 200
      controller.send(:journey?).should be_truthy
    end
  end

  describe 'WidgetHelper coverage' do
    it 'returns combined and unique journey filters including hidden ones' do
      helper_obj = Class.new { include Dashboard::Helpers::WidgetHelper }.new

      allow(Account).to receive(:current).and_return(@account)
      # Stub custom journey request filters to include a specific id
      service = double('JourneyFiltersService')
      allow(@account).to receive(:safe_send).with(:custom_journey_request_filters).and_return(service)
      allow(service).to receive(:my_journey_request_filters).and_return([OpenStruct.new(id: 42, data: { advanced_data_hash: nil })])

      list = helper_obj.journey_filter_list
      list.should include('42')
      list.should include('in_progress')
      list.should include(*Journeys::Filter::MY_DASHBOARD_HIDDEN_FILTERS)
      list.uniq.should eq(list)
    end

    it 'returns SPECIAL_CATEGORIES immediately for journey category_list' do
      helper_obj = Class.new { include Dashboard::Helpers::WidgetHelper }.new
      allow(Account).to receive(:current).and_return(@account)

      categories = helper_obj.category_list('journey')
      categories.should eq(Dashboard::Constants::SPECIAL_CATEGORIES['journey'])
    end

    it 'computes category_list from fields for non-special module (ticket)' do
      helper_obj = Class.new { include Dashboard::Helpers::WidgetHelper }.new
      allow(Account).to receive(:current).and_return(@account)

      fake_field_dropdown = OpenStruct.new(
        field_type: 'custom',
        all_multi_select_field?: false,
        dom_type: 'dropdown',
        lookup_field?: false,
        name: 'priority',
        prefered_ff_col: nil
      )
      fake_field_lookup = OpenStruct.new(
        field_type: 'custom',
        all_multi_select_field?: false,
        dom_type: 'text',
        lookup_field?: true,
        name: 'asset',
        prefered_ff_col: 'asset_id'
      )

      allow(@account).to receive(:safe_send).with('ticket_fields_from_cache').and_return([fake_field_dropdown, fake_field_lookup])

      categories = helper_obj.category_list(:ticket)
      categories.should include('priority')
      categories.should include('asset_id')
    end
  end
end
