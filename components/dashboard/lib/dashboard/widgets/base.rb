# frozen_string_literal: true

module Dashboard::Widgets
  class Base
    include Dashboard::Widgets::CommonMethods

    def initialize(dashboard, options = {})
      @dashboard = dashboard
      @view_type = options.delete(:view_type)
      @options = options
      @error_widgets = {}
      fetched_views = fetch_views
      @widget_trends = if fetched_views.present?
                         fetched_views
                       elsif @error_widgets.present?
                         []
                       else
                         preview_trend(options)
                       end
      @trends = @widget_trends
    end

    def default_scoper
      Account.current.tickets.permissible(User.current)
    end

    def onb_scoper
      Account.current.employee_onboardings
    end

    def ofb_scoper
      Account.current.offboarding_requests
    end

    def get_onboarding_initiator_data
      return {} unless Account.current.employee_onboarding_enabled?
      users = admin_user_ids
      users << Account.current.agent_groups.where(group_id: Account.current.employee_onboarding_groups&.dig('agent')).pluck(:user_id)
      users << Account.current.requester_group_mappings.where(group_id: Account.current.employee_onboarding_groups&.dig('requester')).pluck(:requester_id)
      Account.current.all_users.where(id: users.flatten.compact.uniq).each_with_object({}) { |c, hash| hash[c.id] = c.deactivated_name }
    end

    def get_offboarding_initiator_data
      return {} unless Account.current.features_included?(:offboarding)
      users = admin_user_ids
      users << Account.current.agent_groups.where(group_id: Account.current.employee_offboarding_groups&.dig('agent')).pluck(:user_id)
      users << Account.current.requester_group_mappings.where(group_id: Account.current.employee_offboarding_groups&.dig('requester')).pluck(:requester_id)
      Account.current.all_users.where(id: users.flatten.compact.uniq).each_with_object({}) { |c, hash| hash[c.id] = c.deactivated_name }
    end

    def admin_user_ids
      Account.current.admin_task_agents.ids
    end

    def get_onboarding_status_hash
      FormService::EmpOnboardingConstants::STATUS_BY_KEY.dup.each_with_object({}) { |c, hash| hash[c[0]] = I18n.t("support.employee_onboarding.index.onboarding_ticket_status.#{c[1].to_s}") }
    end

    def get_offboarding_status_hash
      Offboarding::Constants::STATUS_BY_KEY.dup.each_with_object({}) { |c, hash| hash[c[0]] = I18n.t("support.employee_offboarding.index.offboarding_ticket_status.#{c[1].to_s}") }
    end

    def get_journey_initiator_data
      return {} unless Account.current.journeys_enabled?
      users = admin_user_ids
      response = ::Journeys::ApiHelper.fetch_data(:get_stakeholder_data, {})
      users << fetch_users_ids(response) if response.present?
      Account.current.all_users.where(id: users.flatten.compact.uniq).each_with_object({}) { |c, hash| hash[c.id] = c.deactivated_name }
    end

    def fetch_users_ids(response)
      ids = []
      ids << Account.current.all_users.ids if response[:all_requesters].present? && response[:all_agents].present?
      ids << Account.current.requesters.ids if response[:all_requesters].present?
      ids << Account.current.all_agents.ids if response[:all_agents].present?
      ids << Workspace.find_by(display_id: response[:ws_ids]).users.ids if response[:ws_ids].present?
      ids << Account.current.agent_groups.where(group_id: response[:agt_grp_ids]).pluck(:user_id) if response[:agt_grp_ids].present?
      ids << Account.current.requester_group_mappings.where(group_id: response[:req_grp_ids]).pluck(:requester_id) if response[:req_grp_ids].present?
      ids.flatten.uniq
    end

    def get_journey_status_hash
      Journeys::JourneyRequestStatus.to_h.each_with_object({}) { |c, hash| hash[c[0]] = I18n.t("search.journey_request.status.#{c[1].downcase.to_s}") }
    end

    def get_journey_type_hash
      return {} unless Account.current.journeys_enabled?
      response = Journeys::JourneyService.new.get_journey_types
      response.present? ? response['response_data'].flat_map { |cat| cat["journey_types"] }.map { |jt| [jt["journey_type_id"], jt["journey_type_name"]] }.to_h || {} : {}
    end

    def get_journey_owner_data
      return {} unless Account.current.journeys_enabled?
      Account.current.all_agents_from_cache.each_with_object({}) { |c, hash| hash[c.user.id] = c.user.deactivated_name }
    end

    def get_jny_activity_status_hash
      Journeys::JourneyRequestActivityStatus.to_h.each_with_object({}) { |c, hash| hash[c[0]] = I18n.t("search.journey_request_activity.status.#{c[1].downcase.to_s}") }
    end

    def get_jny_activity_type_hash
      return {} unless Account.current.journeys_enabled? && Account.current.esm_jr_activity_dashboard?
      response = Journeys::JourneyService.new.get_jny_activity_types
      response.present? ? response['response_data'].to_h { |h| [h['id'], h['value']] } || {} : {}
    end

    def get_jny_activity_assigned_to_data
      Account.current.all_users_including_guest.each_with_object({}) { |c, hash| hash[c.id] = c.deactivated_name }
    end

    def itil_scoper(itil_scoper)
      if itil_scoper.eql?('change')
        Account.current.itil_changes.permissible(User.current)
      elsif itil_scoper.eql?('release') || itil_scoper.eql?('problem')
        Account.current.send(itil_scoper.pluralize).permissible(User.current)
      end
    end

    def access?(module_name, module_name_in_str)
      return false if onb_ofb_feature_inaccessible?(module_name)
      return true unless CommonConstants::ITIL_MODULES.include?(module_name)
      Account.current.features_included?(:itil_modules) && User.current.privilege?("view_#{module_name_in_str}s".to_sym)
    end

    def onb_ofb_feature_inaccessible?(module_name)
      return true if (module_name.eql?(:onboarding) && !Account.current.features_included?(:employee_onboarding)) ||
        (module_name.eql?(:offboarding) && !Account.current.features_included?(:offboarding))
      false
    end

    def warning_widgets(result, widget_type)
      return result unless warning_privilege?
      widgets = @widgets || @trends
      if widget_type == 'es_widget'
        widgets = widgets.select { |widget| widget.filter_id.is_a? Integer } if @options.empty?
        accessibles = filter_accessibles(widgets)
      else
        group_names = fetch_group_names(widgets)
      end
      widgets.each do |widget|
        widget_id = widget[:id].nil? ? 0 : widget[:id]
        if widget_type == 'es_widget'
          warning_msg = es_widget_warning(widget, accessibles)
        else
          warning_msg = widget_group_warning(widget, group_names)
        end
        widget_message(result, widget_id, warning_msg) unless warning_msg.nil?
      end
      return result
    end

    def warning_privilege?
      @dashboard.is_shared && User.current.privilege?(:manage_agents) &&
      ((@dashboard.accessible.visibility == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] && User.current.all_module_permission) ||
        @dashboard.accessible.visibility == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents])
    end

    def es_widget_warning(widget, accessibles)
      filter_id = (widget[:view].nil? ? widget[:filter_id] : widget[:view]).to_i
      accessible = accessibles[filter_id]
      return if accessible.nil? || accessible.visibility == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]
      return I18n.t('agent_dashboard.widget.warning.myself', name: accessible.user&.name) if filter_accessible_to_only_me?(accessible)
      return I18n.t('agent_dashboard.widget.warning.group', name: accessible.group&.name) if filter_accessible_to_group_agents?(accessible)
    end

    def widget_group_warning(widget, group_names)
      group_id = (widget[:config_data].nil? ? @options[:group] : widget.config_data[:group]).to_i
      I18n.t('agent_dashboard.widget.warning.group', name: group_names[group_id]) if group_id != Dashboard::Constants::ME_GROUP_ID && (dashboard_visibility == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] ||
        (dashboard_visibility == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents] && group_id != dashboard_group))
    end

    def dashboard_visibility
      @options.empty? ? @dashboard.accessible.visibility : @options[:visibility].to_i
    end

    def dashboard_group
      @options.empty? ? @dashboard.accessible.group_id : @options[:group_id].to_i
    end

    def filter_accessible_to_only_me?(accessible)
      accessible.visibility == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
    end

    def filter_accessible_to_group_agents?(accessible)
      accessible.visibility == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents] && (dashboard_visibility == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] ||
        (dashboard_visibility == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents] && accessible.group_id != dashboard_group))
    end

    def widget_message(result, widget_id, warning_msg)
      if widget_id == 0
        result["#{widget_id}"].nil? ? result.merge!({ warning: warning_msg }) : result["#{widget_id}"]['warning'] = warning_msg
      else
        result["#{widget_id}"].nil? ? result[widget_id]['warning'] = warning_msg : result["#{widget_id}"]['warning'] = warning_msg
      end
    end

    def filter_accessibles(widgets)
      filter_ids = @options.empty? ? widgets.map { |widget| widget.filter_id } : @trends[0][:view]
      Account.current.user_accesses.filter_accesses.where(accessible_id: filter_ids).preload(:user, :group).map { |acc| [acc.accessible_id, acc] }.to_h
    end

    def fetch_group_names(widgets)
      if @options.empty?
        group_ids = widgets.map { |widget| widget.config_data[:group].to_i if widget.config_data[:group] != '-1' }
      else
        group_ids = @options[:group].to_i if @options[:group] != '-1'
      end
      Group.where(id: group_ids).map { |group| [group.id, group.name] }.to_h
    end

    # TODO Remove this feature check after Ember dashboard GA
    def handle_inaccessible_widget(widget_id)
      @error_widgets["#{widget_id}"] = { error: WIDGET_INACCESSIBLE }
    end

    # TODO Remove this feature check after Ember dashboard GA
    def handle_widget_error(widget_id)
      error_value = WIDGET_ERROR
      @error_widgets["#{widget_id}"] = { error: error_value }
    end

    def current_context(ws_id)
      Account.current.workspaces_from_cache_by_display_ids.fetch(ws_id.to_i, Account.current.workspaces_from_cache_by_display_ids[Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
    end
  end
end
