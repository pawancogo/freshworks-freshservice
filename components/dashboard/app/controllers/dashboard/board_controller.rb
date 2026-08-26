# frozen_string_literal: true

module Dashboard
  class BoardController < Dashboard::ApplicationController
    include Task::TaskFiltersHelper
    include Dashboard::ValidationConcern
    include Dashboard::Constants
    include Dashboard::Privileges
    include Redis::RedisKeys
    include Dashboard::BoardConcern
    include AgentAvailabilityUtil
    include Gamification::GamificationUtil
    include GettingStarted::AccountOnboardingConcern


    around_replica_for(actions: %i[widgets_data fetch_filter_data])

    before_action(only: [:clone, :index, :create]) { |c| c.requires_feature :team_dashboard }
    before_action :can_create_dashboard?, only: [:create]
    before_action :check_dashboard_privilege, only: [:show, :update, :clone, :more_info, :destroy]
    before_action :valid_module_type, only: [:widget_data_preview]
    before_action :validate_type, :validate_round_robin_enabled, :feature_check, only: [:widgets_data, :widget_data_preview, :fetch_filter_data]
    before_action :itil_privilege_check, only: [:widget_data_preview, :fetch_filter_data]
    before_action :validate_sync, only: :update
    before_action :validate_clone_params, only: :clone
    before_action :validate_delete_params, only: :destroy
    after_action :save_onboarding_progress, only: [:show], if: -> { can_save_progress? }

    def index
      render_dashboard_details(item: fetch_dashboard_data, view: :associated_skeleton, root: :dashboards)
    end

    def show
      load_options = []
      load_options.push(SideLoadOption.new(:updated_by_user, UserBlueprint, :basic, :user)) if @item.updated_by_user
      meta = { groups: GroupBlueprint.render(current_user.groups, view: :basic) }
      options = { view: :dashboard_details, root: :dashboard, meta: meta }
      response_data = SideLoader.new(blueprint: Dashboard::BoardBlueprint, object: @item, blueprint_options: options, load_options: load_options).render
      render_data(response_data)
    end

    def create
      return render_dashboard_details(item: @item, status: :created) if @item.save
      render_errors(@item.errors)
    end

    def update
      delegator_params = build_delegator_hash
      return unless valid_validator?(board_delegator(@item, delegator_params), action_name.to_sym)
      return unless assign_dashboard_attributes
      return render_dashboard_details(item: @item) if @item.save
      render_errors(@item.errors)
    end

    def destroy
      if @item.destroy
        @response_data = { success: true, message: I18n.t('js_translations.agent_dashboard.team_dashboard.success.delete', dashboard_name: @item.name) }
        render '/response'
      else
        render_errors(@item.errors)
      end
    end

    def clone
      clone_attributes
      delegator_params = build_delegator_hash
      return unless valid_validator?(board_delegator(@item, delegator_params), action_name.to_sym)
      return render_dashboard_details(item: @item, status: :created) if @item.save
      render_errors(@item.errors)
    end

    def more_info
      render_dashboard_details(item: @item, view: :more_info, root: nil)
    end

    def widgets_data
      safe_send(params['type'])
    end

    def widget_data_preview
      MODULE_NAME_VS_TYPE[:task].eql?(module_type) ? widget_configuration_data_for_task_module : widget_configuration_data_for_modules
      render_data({ filters: @filters, category: @category || [], groups: @groups || [], sub_filters: @sub_filters || [] })
    end

    def fetch_filter_data
      safe_send("#{params['type']}_preview")
    end

    def fetch_task_parent_module_data
      filter_id = params[:filter_id]
      categories = fetch_task_parent_module_fields(filter_id) if filter_id.present?
      render_data({ category: categories })
    end

    private

    # methods defined ["score_card"]
    WIDGET_MODULE_NAMES.each do |widget_name|

      widget_klass = WIDGET_MODULES_BY_KLASS[widget_name].constantize

      define_method widget_name do
        begin
          if @item.is_shared && params['visibility']
            @item.accessible.visibility = params['visibility']
            @item.accessible.group_id = params['group_id']
          end
          render_data({
            widgets: widget_klass.new(@item, {view_type: params[:view]}).result,
            last_dump_time: Time.now.to_i,
            dashboard: { last_modified_since: @item.updated_at.to_i }
          })
        rescue SearchService::Errors::RequestTimedOutException
          render_request_error(:timed_out, :request_timeout)
        end
      end

      define_method "#{widget_name}_preview" do
        if widget_name.eql?('approval')
          valid_module = true
          # Sending --> options = { preview_request: true } to change response format of this api
          # from --> preview_data: { widget_id: { ... } }
          # to --> preview_data: { ... } for existing gamification widgets.
          # This is done inorder to make the response consistent across widgets.
          options = { preview_request: true }
        elsif GAMIFICATION_WIDGETS.include?(widget_name)
          options = { preview_request: true, workspace_id: params[:workspace_id] }
          valid_module = true
        else
          options = params.slice(*Dashboard::Constants.safe_send("#{widget_name}_preview_fields"))
          valid_module = widget_klass.valid_config?(options)
        end
        if valid_module == true
          preview_data = widget_klass.new(@item, options).preview
          render_base_error(:internal_error, preview_data[:status]) and return if preview_data[:error]
          render_data({preview_data: preview_data})
        else
          render_request_error(:invalid_values, :bad_request, valid_module)
        end
      end
    end

    def validate_type
      return if WIDGET_MODULE_NAMES.include?(params['type'])
      render_request_error(:invalid_values, :bad_request, fields: 'type')
      false
    end

    def valid_module_type
      @module_name_filter = MODULE_TYPE_VS_NAME[module_type]
      return if @module_name_filter
      render_request_error(:invalid_values, :bad_request, fields: 'type')
      false
    end

    def validate_sync
      render_errors({ changes_detected: :changes_detected }) unless @item.updated_at.to_i.eql?(cname_params.delete(:loaded_at))
    end

    def feature_check
      if (GAMIFICATION_WIDGETS.include?(params['type']) && !gamification_feature?(current_account)) ||
        (params[:type].eql?('freshvisual') && !current_account.features_included?(:freshvisuals)) ||
        (Dashboard::Constants::MODULE_NAME_VS_TYPE[:onboarding].eql?(params['module_type'].to_i) &&
          !Account.current.features_included?(:employee_onboarding)) ||
        (Dashboard::Constants::MODULE_NAME_VS_TYPE[:offboarding].eql?(params['module_type'].to_i) &&
          !Account.current.features_included?(:offboarding))
        render body: 'Unauthorized Access', status: :unauthorized and return false
      end
    end

    def itil_privilege_check
      return unless module_type && itil_module?
      module_name = "view_#{MODULE_TYPE_VS_NAME[module_type]}s".to_sym
      render body: 'Unauthorized Access', status: :unauthorized and return false unless current_user.privilege?(module_name)
    end

    def default_filters
      if ticket?
        ::Ticket::TicketsFilter.default_views_without_spam_delete
      elsif onboarding?
        Onboarding::Filter.default_views
      elsif offboarding?
        Offboarding::Filter.default_views
      elsif journey?
        Dashboard::Services::Journey.new(current_account: current_account, current_user: current_user).default_journey_filters
      elsif task?
        Task::Filters::CustomTaskFilter.default_views
      else
        "#{@module_name_filter.to_s.classify}::Filter".constantize.default_views_without_spam_delete
      end
    end

    def validate_round_robin_enabled
      # For default dashboard - account should have round_robin feature, account should have atleast one round robin group, user should have manage_agent_availability privilege
      # For Team dashboard - account should have round_robin feature, account should have atleast one round robin group, user may or may not have manage_agent_availability privilege if the item is shared
      return unless 'agent_availability'.eql?(params[:type])
      render_request_error(:require_feature, :forbidden, feature: 'round robin') and return unless round_robin_feature?
      render_request_error(:round_robin_group_error, :forbidden) and return unless round_robin_groups?
      render_request_error(:user_unauthorized_access, :forbidden) unless manage_agent_availability_privilege? or @item.is_shared
    end

    def module_type
      @module_type ||= params[:module_type].to_i
    end

    def itil_module?
      (module_type == MODULE_NAME_VS_TYPE[:change] || module_type == MODULE_NAME_VS_TYPE[:problem] || module_type == MODULE_NAME_VS_TYPE[:release])
    end

    def ticket?
      module_type == MODULE_NAME_VS_TYPE[:ticket]
    end

    def onboarding?
      module_type == MODULE_NAME_VS_TYPE[:onboarding]
    end

    def offboarding?
      module_type == MODULE_NAME_VS_TYPE[:offboarding]
    end

    def journey?
      module_type == MODULE_NAME_VS_TYPE[:journey]
    end

    def render_dashboard_details(item: nil, view: :dashboard_details, root: :dashboard, meta: nil, status: :ok)
      render_view(Dashboard::BoardBlueprint, item, status, {view: view, root: root, meta: meta})
    end

    def check_dashboard_privilege
      if @item.is_shared
        render_request_error(:require_feature, 403, feature: :team_dashboard.to_s.titleize) and return unless current_account.features_included?(:team_dashboard)
        return access_denied unless check_team_dashboard_privilege
      end
      true
    end

    def check_team_dashboard_privilege
      return false unless read_actions || required_privilege?
      accessible = @item.accessible
      type, group_id, user_id = accessible.visibility, accessible.group_id, accessible.user_id
      return current_user.agent_groups.where(group_id: group_id).exists? if type == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents]
      return current_user.id == user_id if type == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
      return user_accessible_ws_ids.include?(accessible.workspace_id) if Workspace.multi_workspace_mode? && type == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents]
      return true if type == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]
    end

    def read_actions
      show? || params[:action].eql?('more_info')
    end

    def can_create_dashboard?
      if Workspace.multi_workspace_mode?
        # Business agent can create a new dashboard within multi workspace account only if they have the "manage team dashboards" privilege in any of business workspace.
        return access_denied if current_user.business_agent? && !privilege_in_business_workspace?
      else
        # Business agent can't create a new dashboard within a single workspace account (IT workspace), even if they have the "manage team dashboards" privilege.
        return access_denied if current_user.business_agent?
      end
    end

    def required_privilege?
      if Workspace.multi_workspace_mode?
        return required_privilege_for_clone? if current_action?('clone')
        check_required_privilege_for_multi_ws(@item)
      else
        current_user.it_agent? && current_user.privilege?(:manage_team_dashboards)
      end
    end

    def user_accessible_ws_ids
      @user_accessible_ws_ids ||= current_user.workspaces.visible.pluck(:display_id)
    end

    def fetch_dashboard_data
      return fetch_multi_ws_dashboard_data if Workspace.multi_workspace_mode?
      current_account.dashboards.joins("LEFT JOIN admin_user_accesses access ON access.account_id = dashboards.account_id AND
      access.accessible_id = dashboards.id AND access.accessible_type = 'Dashboard::Board'
      LEFT JOIN agent_groups ON access.group_id = agent_groups.group_id AND access.account_id = agent_groups.account_id").where(
        ['(dashboards.is_shared = false AND dashboards.user_id = ?) OR access.visibility = ? OR (access.visibility = ? AND agent_groups.user_id = ?) OR (access.visibility = ? AND access.user_id = ?)',
         current_user.id, Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], current_user.id,
         Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me], current_user.id]).order(:is_shared, :name).to_a
    end

    def fetch_multi_ws_dashboard_data
      current_account.dashboards.joins("LEFT JOIN admin_user_accesses access ON access.account_id = dashboards.account_id AND
      access.accessible_id = dashboards.id AND access.accessible_type = 'Dashboard::Board'
      LEFT JOIN agent_groups ON access.group_id = agent_groups.group_id AND access.account_id = agent_groups.account_id").where(
        ['(dashboards.is_shared = false AND dashboards.user_id = ?) OR access.visibility = ? OR (access.visibility = ? AND agent_groups.user_id = ?) OR (access.visibility = ? AND access.user_id = ?) OR (access.visibility = ? AND access.workspace_id IN (?))',
         current_user.id, Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents],
         Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], current_user.id,
         Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me], current_user.id,
         Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents], user_accessible_ws_ids
       ]).order(:is_shared, :name).to_a
    end
  end
end
