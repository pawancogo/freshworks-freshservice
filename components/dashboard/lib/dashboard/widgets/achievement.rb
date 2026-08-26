# frozen_string_literal: true

module Dashboard::Widgets
  class Achievement < Base
    private

    def fetch_views
      return if @options.delete(:preview_request)
      return unless @dashboard
      @widgets = @dashboard.achievement_widgets
      @widgets.each_with_object([]) do |widget, result|
        unless widget.active
          handle_inaccessible_widget(widget.id)
          next
        end
        widget_data = { id: widget.id }
        widget_data[:workspace_id] = widget.config_data[:workspace_id]
        result << widget_data
      end
    end

    def fetch_count
      count_result = Dashboard::Widgets::TrendCount.new(false, trend_count_options).fetch_achievement_details
      count_result.as_json
      count_result.merge!(@error_widgets) unless @error_widgets.nil?
    end

    def preview_trend(options)
      [{ id: nil, workspace_id: options[:workspace_id] }]
    end
  end
end
