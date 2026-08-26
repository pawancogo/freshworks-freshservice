# frozen_string_literal: true

module Dashboard::Widgets
  module WidgetConfigValidationMethods
    include ::Dashboard::Constants

    def validate_filter_id_and_type(filter_id, module_id)
      # one encoded for time being
      module_name = MODULE_TYPE_VS_NAME[module_id]
      send("#{module_name}_filter?", filter_id, module_name)
    end

    def validate_group_id(group_id)
      # if user has manage_agents and manage_agent_availability priv then user can access all groups in acc expect restricted groups
      # and if uses has only manage_agent_availability he/she can access only assigned groups in MY DASHBOARD.
      group = Account.current.groups.find_by(id: group_id)
      return false if group.nil? || !group.round_robin_enabled? || User.current.unaccessible_group_ids_to_user.include?(group_id)
      return validate_group_id_with_ws(group)
      return User.current.unaccessible_group_ids_to_user.exclude?(group_id) if User.current.privilege?(:manage_agents) && User.current.privilege?(:manage_agent_availability)
      return User.current.agent_groups.find_by(group_id: group_id) if User.current.privilege?(:manage_agent_availability)
      false
    end

    def validate_group_id_with_ws(group)
      manage_agent_avail_ws_ids = User.current.user_workspace_ids(:manage_agent_availability)
      user_manageable_ws_ids = User.current.user_workspace_ids(:manage_agents)
      return true if (manage_agent_avail_ws_ids & user_manageable_ws_ids).include?(group.workspace_id)
      return User.current.agent_groups.find_by(group_id: group.id) if manage_agent_avail_ws_ids.include?(group.workspace_id)
      false
    end

    def validate_group_and_duration(group, duration)
      # if group is -1 then agent
      (group.eql?('-1') || Account.current.groups_from_cache.find { |groups| groups.id == group.to_i }) && (!duration.nil?)
    end

    def ticket_filter?(filter_id, module_name)
      if filter_id.to_i.zero?
        Helpdesk::Filters::CustomTicketFilter::DEFAULT_FILTERS.key?(filter_id) || filter_id.eql?('on_hold') || filter_id.eql?('requested_by_me') # need to revamp this logic
      else
        !Account.current.ticket_filters.my_ticket_filters(User.current).detect { |f| f.id == filter_id.to_i }.nil?
      end
    end

    def problem_filter?(filter_id, module_name)
      Itil::Filters::CustomProblemFilter.default_field_filters.key?(filter_id.to_sym) || custom_itil_filter?(filter_id, module_name)
    end

    def change_filter?(filter_id, module_name)
      Itil::Filters::CustomChangeFilter.default_field_filters.key?(filter_id.to_sym) || custom_itil_filter?(filter_id, module_name)
    end

    def release_filter?(filter_id, module_name)
      Itil::Filters::CustomReleaseFilter.default_field_filters.key?(filter_id.to_sym) || custom_itil_filter?(filter_id, module_name)
    end

    def custom_itil_filter?(filter_id, module_name)
      !Account.current.send("#{module_name}_filters").my_filters(User.current, module_name.to_sym).detect { |f| f.id == filter_id.to_i }.nil?
    end

    def onboarding_filter?(filter_id, module_name)
      Onboarding::Filters::CustomRequestFilter::DEFAULT_FILTERS.key?(filter_id.to_sym) || custom_onboarding_filter?(filter_id)
    end

    def custom_onboarding_filter?(filter_id)
      !Account.current.send('custom_onboarding_request_filters').my_request_filters(User.current, :onboardingrequest, Account.current).detect { |f| f.id == filter_id.to_i }.nil?
    end

    def offboarding_filter?(filter_id, module_name)
      Offboarding::Filters::CustomRequestFilter::DEFAULT_FILTERS.key?(filter_id.to_sym) || custom_offboarding_filter?(filter_id)
    end

    def custom_offboarding_filter?(filter_id)
      !Account.current.send('custom_offboarding_request_filters').my_request_filters(User.current, :offboardingrequest, Account.current).detect { |f| f.id == filter_id.to_i }.nil?
    end

    def journey_filter?(filter_id, module_name)
      filter_id = filter_id.to_s
      Dashboard::Services::Journey.new(current_account: Account.current, current_user: User.current).default_journey_filters.map { |filter| filter[:id] }.include?(filter_id) || custom_journey_filter?(filter_id)
    end

    def custom_journey_filter?(filter_id)
      Dashboard::Services::Journey.new(current_account: Account.current, current_user: User.current).custom_journey_filters.map { |filter| filter.id.to_s }.include?(filter_id)
    end

    def task_filter?(filter_id, module_name)
      return true unless Account.current.itsm_task_search?
      Task::Filters::CustomTaskFilter.default_views.any? { |view| view[:id] == filter_id.to_s } || custom_task_filter?(filter_id) || TASK_FILTERS_ID.include?(filter_id)
    end

    def custom_task_filter?(filter_id)
      Account.current.task_custom_filters.my_task_filters(User.current).detect { |f| f.id == filter_id.to_i }.present?
    end
  end
end
