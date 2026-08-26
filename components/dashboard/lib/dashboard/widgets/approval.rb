# frozen_string_literal: true

module Dashboard::Widgets
  class Approval < Base
    private

    def fetch_views
      return unless @options.blank?
      @widgets = @dashboard.approval_widgets
      @widgets.map { |widget| { id: widget.id } }
    end

    def fetch_count
      count_result = Dashboard::Widgets::TrendCount.new(false, trend_count_options).fetch_approval_details
      count_result.as_json
    end
  end
end
