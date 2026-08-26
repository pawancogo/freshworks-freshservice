# frozen_string_literal: true

module Dashboard
  module BoardConcern
    extend ActiveSupport::Concern

    include Dashboard::Constants
    include Gamification::GamificationUtil
    include DefaultLocaleConcern

    private

    def sanitize_params
      ParamsHelper.assign_and_clean_params({ widgets: :widgets_attributes }, cname_params)
      sanitize_widgets_attributes if cname_params.key?(:widgets_attributes)
    end

    def sanitize_widgets_attributes
      cname_params[:widgets_attributes].each do |widget|
        widget[:config_data].each { |widget_attr, value| widget[widget_attr] = value }
        widget.delete(:config_data)
        widget[:_destroy] = widget.delete(:deleted) if widget[:deleted] == true
        widget[:widget_type] = widget.delete(:type) if widget[:type]
      end
    end

    def build_delegator_hash
      cname_params.select { |key, _value| [:name, :widgets_attributes, :visibility].include?(key.to_sym) }
    end

    def before_build_object
      cname_params[:widgets_attributes] ||= []
    end

    def build_object
      @item = current_user.agent.shared_dashboards.build(cname_params)
      delegator_params = build_delegator_hash
      return unless valid_validator?(board_delegator(@item, delegator_params), action_name.to_sym)
      cname_params[:visibility][:user_id] = current_user.id
      @item.accessible_attributes = cname_params[:visibility]
    end

    def assign_dashboard_attributes
      @item.assign_attributes(cname_params)
      return !@item.is_shared if cname_params[:visibility].nil?
      if (cname_params[:visibility][:visibility] == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] and
        @item.user_id != current_user.id) or (cname_params[:visibility][:visibility] == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents] and
        !@item.user.agent_groups.where(group_id: cname_params[:visibility][:group_id]).exists?)
        return false unless check_dashboard_count
        cname_params[:visibility][:user_id] = current_user.id
        @item.user_id = current_user.id
      end
      @item.accessible_attributes = cname_params[:visibility]
    end

    def check_dashboard_count
      if current_user.agent.shared_dashboards.count >= SHARED_DASHBOARD_MAX_COUNT
        @item.errors.add(:max_dashboard_reached, 'true')
        render_custom_errors(@item, false)
        return false
      end
      true
    end

    def clone_attributes
      new_item = @item.dup
      new_item.is_shared = true unless new_item.is_shared
      new_item.user_id = current_user.id
      @item.widgets.each do |widget|
        new_item.widgets << widget.dup unless widget.widget_type == WIDGET_MODULE_TOKEN_BY_NAME['achievement']
      end
      cname_params[:visibility][:user_id] = current_user.id
      new_item.accessible_attributes = cname_params[:visibility]
      new_item.name = cname_params[:name]
      @item = new_item
    end

    def load_object
      # TODO handle account's limitation case & agent's privilege case
      @item ||= scoper
      log_and_render_404 if @item.nil?
    end

    def seed_dashboard
      # set_locale from DefaultLocaleConcern runs after the load_object callback
      set_locale
      # module_type should be specified first before filter_id
      widget_attributes = [
        {
          name: I18n.t('helpdesk.tickets.views.overdue'), width: 1, height: 1, x: 0, y: 0,
          module_type: MODULE_NAME_VS_TYPE[:ticket],
          filter_id: 'overdue', threshold_min: 3, widget_type: WIDGET_MODULE_TOKEN_BY_NAME['scorecard']
        },
        {
          name: I18n.t('helpdesk.tickets.views.due_today'), width: 1, height: 1, x: 1, y: 0,
          module_type: MODULE_NAME_VS_TYPE[:ticket],
          filter_id: 'due_today', threshold_min: 10, widget_type: WIDGET_MODULE_TOKEN_BY_NAME['scorecard']
        },
        {
          name: I18n.t('helpdesk.tickets.views.open'), width: 1, height: 1, x: 2, y: 0,
          module_type: MODULE_NAME_VS_TYPE[:ticket],
          filter_id: 'open', threshold_min: 30, widget_type: WIDGET_MODULE_TOKEN_BY_NAME['scorecard']
        },
        {
          name: I18n.t('helpdesk.tickets.views.on_hold'), width: 1, height: 1, x: 3, y: 0,
          module_type: MODULE_NAME_VS_TYPE[:ticket],
          filter_id: 'on_hold', threshold_min: 15, widget_type: WIDGET_MODULE_TOKEN_BY_NAME['scorecard']
        },
        {
          name: I18n.t('agent_dashboard.unassigned'), width: 1, height: 1, x: 4, y: 0,
          module_type: MODULE_NAME_VS_TYPE[:ticket],
          filter_id: 'new', threshold_min: 3, widget_type: WIDGET_MODULE_TOKEN_BY_NAME['scorecard']
        },
        {
          name: I18n.t('helpdesk.tickets.views.monitored_by'), width: 1, height: 1, x: 5, y: 0,
          module_type: MODULE_NAME_VS_TYPE[:ticket],
          filter_id: 'monitored_by', threshold_min: 15, widget_type: WIDGET_MODULE_TOKEN_BY_NAME['scorecard']
        },
        {
          name: I18n.t('helpdesk.realtime_dashboard.unresolved_tickets_by_priority'), width: 2, height: 3, x: 0, y: 1,
          module_type: MODULE_NAME_VS_TYPE[:ticket],
          filter_id: 'unresolved', category: 'priority', widget_type: WIDGET_MODULE_TOKEN_BY_NAME['piechart']
        },
        {
          name: I18n.t('helpdesk.realtime_dashboard.unresolved_tickets_by_status'), width: 2, height: 3, x: 2, y: 1,
          module_type: MODULE_NAME_VS_TYPE[:ticket],
          filter_id: 'unresolved', category: 'status', widget_type: WIDGET_MODULE_TOKEN_BY_NAME['piechart']
        },
        {
          name: I18n.t('helpdesk.tickets.views.new_and_my_open'), width: 2, height: 3, x: 4, y: 1,
          module_type: MODULE_NAME_VS_TYPE[:ticket],
          filter_id: 'new_and_my_open', category: 'priority', widget_type: WIDGET_MODULE_TOKEN_BY_NAME['barchart']
        }
      ]
      if gamification_feature?
        gamification_widget_attributes = [
          {
            name: I18n.t('js_translations.agent_dashboard.cards.default.title.leader_board'), width: 2, height: 2, x: 2, y: 4,
            module_type: MODULE_NAME_VS_TYPE[:other],
            filter_id: nil, widget_type: WIDGET_MODULE_TOKEN_BY_NAME['leaderboard']
          },
          {
            name: I18n.t('js_translations.agent_dashboard.cards.default.title.achievements'), width: 2, height: 3, x: 0, y: 4,
            module_type: MODULE_NAME_VS_TYPE[:other],
            filter_id: nil, widget_type: WIDGET_MODULE_TOKEN_BY_NAME['achievement']
          }
        ]
        gamification_widget_attributes.each { |widget| widget[:workspace_id] = Workspace.primary_workspace_display_id }
        widget_attributes.concat(gamification_widget_attributes)
      end

      widget_attributes.concat(WorkspaceStrategies::Helpers::Dashboard.fetch(:onboarding_widgets)) if Account.current.features_included?(:employee_onboarding)
      widget_attributes.concat(WorkspaceStrategies::Helpers::Dashboard.fetch(:offboarding_widgets)) if Account.current.features_included?(:offboarding)
      widget_attributes.concat(WorkspaceStrategies::Helpers::Dashboard.fetch(:journey_widgets)) if Account.current.journeys_enabled?
      widget_attributes.concat(WorkspaceStrategies::Helpers::Dashboard.fetch(:journey_request_activities_widgets)) if Account.current.journeys_enabled? && Account.current.esm_jnys_activity_list? && Account.current.esm_jr_activity_dashboard?

      Sharding.run_on_primary do
        begin
          @item = current_user.agent.create_default_dashboard!(widgets_attributes: widget_attributes)
        rescue => e
          NewRelic::Agent.notice_error(e)
          @item = current_user.agent.create_default_dashboard
        end
      end
    end

    def scoper
      if params[:id].nil?
        current_user.agent.default_dashboard || seed_dashboard
      else
        current_account.team_dashboards.find_by(id: params[:id])
      end
    end

    def filter_scoper
      return unless CommonConstants::DASHBOARD_MODULES.include?(@module_name_filter)
      filter_name = "#{@module_name_filter}_filters"
      if ticket?
        @ticket_filters ||= current_account.safe_send(filter_name).my_ticket_filters(current_user)
      elsif onboarding?
        filter_name = 'custom_onboarding_request_filters'
        @onboarding_filters ||= current_account.safe_send(filter_name).my_request_filters(current_user, :onboardingrequest, current_account)
      elsif offboarding?
        filter_name = 'custom_offboarding_request_filters'
        @offboarding_filters ||= current_account.safe_send(filter_name).my_request_filters(current_user, :offboardingrequest, current_account)
      elsif journey?
        @journey_filters ||= Dashboard::Services::Journey.new(current_account:, current_user:).custom_journey_filters
      elsif task?
        @task_filters ||= current_account.safe_send(:task_custom_filters).my_task_filters(current_user)
      else
        @my_filters ||= current_account.safe_send(filter_name).my_filters(current_user, @module_name_filter)
      end
    end

    def group_scoper
      # if user has manage_agents and manage_agent_availability priv then user can access all groups in acc expect restricted groups
      # and if uses has only manage_agent_availability he/she can access only assigned groups.
      group_list_scoper = Account.current.groups.round_robin_groups.where.not(id: User.current.unaccessible_group_ids_to_user)
      manage_agent_avail_ws_ids = User.current.user_workspace_ids(:manage_agent_availability)
      manage_user_ws_ids = User.current.user_workspace_ids(:manage_agents)
      group_list = group_list_scoper.where(workspace_id: (manage_agent_avail_ws_ids & manage_user_ws_ids)) + User.current.groups.round_robin_groups.where(workspace_id: (manage_agent_avail_ws_ids - manage_user_ws_ids))
      group_list.map { |group| { name: group.name, value: group.id } }
    end

    def my_group_scoper
      groups = [{ name: I18n.t('agent_dashboard.current_user', name: current_user.name), value: ME_GROUP_ID }]
      ws_gp_by_scp = current_user.privileged_workspaces_groups_by_scope(:tickets, :manage_tickets)
      ws_gp_by_scp.each do |scope, scpd|
        next if scpd[:ws].blank?
        case scope
        when /all/
          groups.concat(Account.current.groups.where("id not in (?) AND workspace_id in (?)", current_user.unaccessible_group_ids_to_user.presence || 0, scpd[:ws]).map { |group| { name: group.name, value: group.id } })
        when /group/
          groups.concat(Account.current.groups.where(id: scpd[:gp], type: 'Group'.freeze, workspace_id: scpd[:ws]).select('`groups`.name,`groups`.id').map { |group| { name: group.name, value: group.id } })
        end
      end
      groups
    end

    def category_scoper
      categories = []
      mod = MODULE_TYPE_VS_NAME[@module_type]
      archived_workspace_ids = current_account.archived_ws_ids_from_cache
      fields = mod.eql?(:ticket) ? current_account.active_ticket_fields_from_cache : current_account.safe_send("#{mod}_fields_from_cache")
      fields.each do |field|
        next if mod == :change && field.field_type.eql?('default_change_window')
        next if field.workspace_id.present? && archived_workspace_ids.include?(field.workspace_id)
        next if field.all_multi_select_field?
        opt_hsh = { value: field.name, name: field.translated_label, default: field.is_default_field? } if field.dom_type.eql?('dropdown_blank') || field.dom_type.eql?('dropdown')
        next if opt_hsh.blank?
        opt_hsh[:workspace_id] = field.workspace_id
        categories << opt_hsh
      end
      categories.sort_by! { |category| category[:name].downcase }
    end

    def onboarding_offboarding_or_journey?
      onboarding? || offboarding? || journey?
    end

    def task?
      Account.current.itsm_task_search? && module_type == MODULE_NAME_VS_TYPE[:task]
    end

    def category_scoper_for_onbofb_jrny
      return [
        { value: 'requester_id', name: I18n.t('dashboard.widget.onbofb.initiated_by'), default: true },
        { value: 'status', name: I18n.t('dashboard.widget.onbofb.status'), default: true }
      ] if onboarding? || offboarding?
      get_journey_category_data
    end

    def get_journey_category_data
      journey_request_categories = [
        { value: 'status', name: I18n.t('journeys.fields.status'), default: true },
        { value: 'type', name: I18n.t('journeys.fields.type'), default: true },
        { value: 'requester_id', name: I18n.t('journeys.fields.requester'), default: true },
        { value: 'owner_id', name: I18n.t('journeys.fields.owner'), default: true }
      ]
      return journey_request_categories unless Account.current.esm_jnys_activity_list? && Account.current.esm_jr_activity_dashboard?
      journey_activity_categories = [
        { value: 'journey_request_status', name: I18n.t('js_translations.journeys.widgets.journey_activity_categories.journey_request_status'), default: true, type: JOURNEY_ACTIVITY_TYPE, options: { 'column_name' => 'journeyrequest.status' } },
        { value: 'status', name: I18n.t('js_translations.journeys.widgets.journey_activity_categories.activity_status'), default: true, type: JOURNEY_ACTIVITY_TYPE },
        { value: 'journey_request_type', name: I18n.t('journeys.fields.type'), default: true, type: JOURNEY_ACTIVITY_TYPE, options: { 'column_name' => 'journeyrequest.type' } },
        { value: 'type', name: I18n.t('js_translations.journeys.widgets.journey_activity_categories.activity_type'), default: true, type: JOURNEY_ACTIVITY_TYPE },
        { value: 'assignee_id', name: I18n.t('assigned_to'), default: true, type: JOURNEY_ACTIVITY_TYPE }
      ]
      (journey_request_categories + journey_activity_categories).uniq
    end

    def widget_configuration_data_for_task_module
      @filters = if Account.current.itsm_task_search? && !filter_scoper.nil?
        filter_scoper.map do |view|
          filter_data = { id: view.id, name: view.name, default: false }
          filter_data[:workspace_meta] = Account.current.ws_logo_from_cache[view.workspace_id]
          filter_data
        end.concat(default_filters)
      else
        TASK_FILTERS.map { |filter| { id: filter[0], name: filter[1], default: filter[2] } }
      end
      @sub_filters = TASK_OPTIONS.map { |view| { id: view[0], name: I18n.t(view[1]), default: false } }
    end

    def widget_configuration_data_for_modules
      unless filter_scoper.nil?
        @filters = filter_scoper.map do |view|
          filter_data = { id: view.id, name: view.name, default: false }
          # Adding type here to d/f JR views and JRA views
          filter_data[:sub_module_type] = view.model_class_name if view.model_class_name.eql?(JOURNEY_ACTIVITY_TYPE)
          filter_data[:workspace_meta] = Account.current.ws_logo_from_cache[view.workspace_id]
          filter_data
        end.concat(default_filters)
      end
      if 'barchart'.eql?(params[:type]) or 'piechart'.eql?(params[:type])
        @category = onboarding_offboarding_or_journey? ? category_scoper_for_onbofb_jrny : category_scoper
      end
      @groups = group_scoper if 'agent_availability'.eql?(params[:type])
      @groups = my_group_scoper if FRESHVISUAL_WIDGETS.include?(params[:type])
    end
  end
end
