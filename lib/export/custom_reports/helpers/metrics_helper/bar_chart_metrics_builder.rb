# frozen_string_literal: true

module Export::CustomReports::Helpers::MetricsHelper
  class BarChartMetricsBuilder < MetricsBuilder
    private

    def parse_chart_metrics(chart_metrics)
      @chart_params = chart_metrics
      metric_axis = 'y_axis'
      groupby_axis = 'x_axis'
      if @report_chart_type != 1
        metric_axis = 'x_axis'
        groupby_axis = 'y_axis'
      end
      metric = @chart_params.find { |m| !m[metric_axis.to_sym].nil? }
      @metric_attribute = metric[metric_axis.to_sym]
      return unless @chart_type != 'tabular'
      group_by = @chart_params.find { |m| !m[groupby_axis.to_sym].nil? }
      Rails.logger.info(group_by)
      @group_by_attribute = []
      group_by_blob = {}
      group_by_blob[:name] = group_by[groupby_axis.to_sym][:field_name]
      @group_by_attribute << group_by_blob
    end

    def parse_metric(metrics)
      type = @chart_params.find { |m| !m[:chart_type].nil? }
      @report_chart_type = type[:chart_type]
      super(metrics)
    end
  end
end
