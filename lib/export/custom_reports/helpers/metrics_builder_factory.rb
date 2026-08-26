# frozen_string_literal: true

class Export::CustomReports::Helpers::MetricsBuilderFactory
  class << self
    def create_metrics_builder(metrics, module_name, chart_type, attribute_mapper, transformation_helper)
      case chart_type
      when 'bar', 'horizontal_bar'
        return  Export::CustomReports::Helpers::MetricsHelper::BarChartMetricsBuilder.new(metrics, module_name, attribute_mapper, transformation_helper)
      when 'line'
        return  Export::CustomReports::Helpers::MetricsHelper::LineChartMetricsBuilder.new(metrics, module_name, attribute_mapper, transformation_helper)
      when 'pie'
        return  Export::CustomReports::Helpers::MetricsHelper::PieChartMetricsBuilder.new(metrics, module_name, attribute_mapper, transformation_helper)
      else
        raise 'Invalid chart type'
      end
    end
  end
end
