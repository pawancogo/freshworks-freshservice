# frozen_string_literal: true
module Dashboard::Widgets
  class Freshvisual < Base
    ERROR_OPTIONS = { group: 'group_id' }

    private

    def preview_trend(options)
      [{ id: nil, widget_type: options[:type], group: options[:group], duration: options[:duration] }]
    end

    def fetch_views
      return unless @options.empty?
      @widgets = @dashboard.freshvisual_widgets
      @widgets.each_with_object([]) do |widget, result|
        unless widget.active
          handle_inaccessible_widget(widget.id)
          next
        end
        group_id = widget.config_data[:group].to_i
        if @dashboard.is_shared && freshvisual_widget_inaccessible?(group_id)
          handle_widget_error(widget.id)
        else
          result << { id: widget.id, widget_type: WIDGET_MODULES_BY_NAME[widget.widget_type], group: widget.config_data[:group], duration: '30' }
        end
      end
    end

    def fetch_count
      result_token = Dashboard::Widgets::TrendCount.new(false, trend_count_options(accessibility_options)).fetch_freshvisual
      result_token.merge!(@error_widgets) unless @error_widgets.nil?
      warning_widgets(result_token, 'freshvisual')
    end

    # If filter is not set to Me (Myself) for agent and if agent is not part of the set group or agent doesn't have manage_agents privilege
    def freshvisual_widget_inaccessible?(group_id)
      return unless group_id != ME_GROUP_ID
      workspace_id = Account.current.groups.find_by(id: group_id)&.workspace_id
      return true if workspace_id.nil?
      workspace_permission = User.current.workspace_privileges.find_by(workspace_id: workspace_id)
      return true if workspace_permission.nil?
      !(workspace_permission.all_tickets_permission || ((workspace_permission.group_tickets_permission || workspace_permission&.assigned_tickets_permission) && User.current.user_group_ids.include?(group_id)))
    end

    def accessibility_options
      {view_type: @view_type}
    end

    class << self
      include Dashboard::Widgets::WidgetConfigValidationMethods

      def valid_config?(options)
        validate_group_and_duration(options[:group], options[:duration]) ? true : ERROR_OPTIONS
      end
    end
  end

  class AvgFirstResponse < Dashboard::Widgets::Freshvisual; end

  class AvgResolution < Dashboard::Widgets::Freshvisual; end

  class Sla < Dashboard::Widgets::Freshvisual; end
end
