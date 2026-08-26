# frozen_string_literal: true

module Export::CustomReports::Helpers::MetricsHelper
  class LineChartMetricsBuilder < MetricsBuilder
    protected

    def parse_chart_metrics(chart_metrics)
      @chart_params = chart_metrics
      metric_axis = 'y_axis'
      metric = @chart_params.find { |m| !m[metric_axis.to_sym].nil? }
      @metric_attribute = metric[metric_axis.to_sym]
      return unless @chart_type != 'tabular'
      @group_by_attribute = []
      group_by = @chart_params.find_all { |m| m[metric_axis.to_sym].nil? && m[:chart_type].nil? }
      group_by.each do |m|
        m.each do |_key, hash|
          group_by_blob = {}
          group_by_blob[:name] = hash[:field_name]
          @group_by_attribute << group_by_blob
        end
      end
    end
  end
end
