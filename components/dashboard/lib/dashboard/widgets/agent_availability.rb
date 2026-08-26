# frozen_string_literal: true

module Dashboard::Widgets
  class AgentAvailability < Base
    include Dashboard::Widgets::WidgetConfigValidationMethods
    ERROR_OPTIONS = { fields: 'group' }

    private

    def fetch_views
      return unless @options.empty?
      @widgets = @dashboard.agent_availability_widgets
      @widgets.each_with_object([]) do |widget, result|
        unless widget.active
          handle_inaccessible_widget(widget.id)
          next
        end
        group_id = widget.try(:group) || widget.config_data[:group]
        if @dashboard.is_shared? ? shared_agent_avail_widget_accessible?(group_id.to_i) : validate_group_id(group_id.to_i)
          result << { id: widget.id, group: group_id }
        else
          handle_widget_error(widget.id)
        end
      end
    end

    def fetch_count
      if @options[:fetch_details]
        count_result = Dashboard::Widgets::TrendCount.new(false, trend_count_options).fetch_agent_availability_details
      else
        count_result = Dashboard::Widgets::TrendCount.new(false, trend_count_options).fetch_agent_availability
      end
      count_result.as_json
      count_result.merge!(@error_widgets) unless @error_widgets.nil?
      warning_widgets(count_result, 'agent_availability')
    end

    def preview_trend(options)
      [{ id: nil, group: options[:group] }]
    end

    def shared_agent_avail_widget_accessible?(group_id)
      group = Account.current.groups.find_by(id: group_id)
      return false if !group.round_robin_enabled? || User.current.unaccessible_group_ids_to_user.include?(group_id)
      manage_user_ws_ids = User.current.user_workspace_ids(:manage_agents)
      return true if manage_user_ws_ids.include?(group.workspace_id)
      User.current.groups.pluck(:group_id).include?(group_id)
    end

    class << self
      include Dashboard::Widgets::WidgetConfigValidationMethods

      def valid_config?(options)
        return Account.current.groups.round_robin_groups.exists?(options[:group]) if options[:fetch_details]
        validate_group_id(options[:group].to_i) ? true : ERROR_OPTIONS
      end
    end
  end
end
