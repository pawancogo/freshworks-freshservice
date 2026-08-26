# frozen_string_literal: true

module Export::CustomReports::Helpers::MetricsHelper
  class PieChartMetricsBuilder < MetricsBuilder
    protected

    def parse_chart_metrics(chart_metrics)
      @chart_params = chart_metrics
      metric = @chart_params.find { |m| !m[:y_axis].nil? }
      @metric_attribute = metric[:y_axis]
      return unless @chart_type != 'tabular'
      @group_by_attribute = []
      group_by_blob = {}
      group_by = @chart_params.find { |m| m[:y_axis].nil? && m[:chart_type].nil? }
      group_by_blob[:name] = group_by[:x_axis][:field_name]
      @group_by_attribute << group_by_blob
    end
  end
end
