# frozen_string_literal: true

module Export::CustomReports::Helpers::MetricsHelper
  class MetricsBuilder
    attr_accessor :attribute_mapper

    # rubocop:disable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
    def initialize(metrics, module_type, attribute_mapper, transformation_helper)
      @transformation_helper = transformation_helper
      @metrics = metrics
      @module_type = module_type
      @analytics_resources = Export::CustomReports::AttributeMapper::AnalyticsResourceAttributes.instance
      @attribute_mapper = attribute_mapper
      @chart_type = metrics[:chart_type]
      @chart_params = metrics[:chart_params].map { |m| m.deep_symbolize_keys } if metrics[:chart_params]
      parse_metric(metrics)
      set_fallback_flag
    end

    def config_attribute_ids
      return if @table_attribute_list.nil? || @table_attribute_list.length == 0
      attributes_list = []
      i = 1
      @table_attribute_list.each do |attr|
        field_type = attr[:field_type] || attr[:fieldtype]
        analytic_attr = @attribute_mapper.fetch_attribute_id(attr[:name], field_type)
        next if analytic_attr.nil? || analytic_attr == 'FIELD_MISSING_IN_PRODUCT'
        @table_attribute_list.insert(i, *attr[:nested_fields]) if attr[:nested_fields].present? && attr[:nested_fields].is_a?(Hash)
        is_group_by = analytic_attr['group_by'] = true if @group_by_attribute.find { |x| x[:name] == attr[:name] }
        analytic_attr['index'] = i
        i = i + 1
        attributes_list << @transformation_helper.attribute_transform(analytic_attr, true, false)
        if is_group_by.to_s.to_bool && i != 1
          attributes_list.first.delete('sortType')
          attributes_list.first.delete('sortColumn')
        end
      end
      attributes_list
    end

    def group_by_attributes
      return if @group_by_attribute.nil? || @group_by_attribute.length == 0
      group_by_list = []
      @group_by_attribute.each do |attr|
        field_type = attr[:fieldtype] || attr[:field_type]
        analytic_attr = @attribute_mapper.fetch_attribute_id(attr[:name], field_type)
        group_by_list << @transformation_helper.attribute_transform(analytic_attr, true, false) if (field_type.present? || analytic_attr.present?) && analytic_attr != 'FIELD_MISSING_IN_PRODUCT'
      end
      group_by_list
    end

    def metric_label
      return if @metrics.nil?
      function_label = metric_function_label
      label = nil
      if function_label == 'count'
        label = Export::CustomReports::Constants::Common::MODULE_LABEL_BY_KEY[@metrics[:module_type]]
      else
        label = metric_attribute_label
      end
      "#{Export::CustomReports::Constants::Common::AGGREGATE_FUNCTION_LABEL[function_label.to_sym]} #{label}"
    end

    def metric_attributes
      return if @metric_attribute.nil? || @pick_fallback_metric
      @transformation_helper.attribute_transform(@attribute_mapper.fetch_attribute_id(@metric_attribute[:field_name]), false, true)
    end

    def metric_attribute_label
      return if @metric_attribute.nil?
      @attribute['attributeLabel']
    end

    def metric_function
      label = metric_function_label
      return if label.nil?
      Export::CustomReports::Constants::MetricsConstants::AGGREGATE_MAP[label.to_sym]
    end

    def fetch_metric_resource
      report_module = Export::CustomReports::Constants::Common::MODULE.find { |x| x[3] == @module_type }
      resource = {}
      resource['id'] = @attribute_mapper.fetch_resource_id
      resource['applicationId'] = 1
      resource['label'] = report_module[1]
      resource['physicalResource'] = {
        id: resource['id'],
        name: report_module[2]
      }
      resource['associationCount'] = nil
      resource['defaultDateAttribute'] = nil
      resource['custom'] = false
      resource
    end

    protected

    def fetch_metric_analytic_attribute
      return if @metric_attribute.nil?
      @attribute_mapper.fetch_attribute_id(@metric_attribute[:field_name])
    end

    def metric_function_label
      return if @metric_attribute.nil?
      return 'count' if @pick_fallback_metric
      @metric_attribute[:aggregate]
    end

    def parse_table_metrics(table_metrics)
      @group_by_attribute = []
      @table_params = table_metrics
      @group_by_attribute << @table_params[:group_by] if @table_params[:group_by].present?
      @table_attribute_list = @table_params[:attr_list]
    end

    def parse_metric(metrics)
      parse_chart_metrics(@chart_params) if metrics[:chart_params]
      parse_table_metrics(metrics[:table_params]) if metrics[:table_params]
    end

    def set_fallback_flag
      @attribute = fetch_metric_analytic_attribute
      @pick_fallback_metric = true if @attribute.present? && (@attribute == 'FIELD_MISSING_IN_PRODUCT' || (%w[l0_integer_ci_01 l0_bigint_ci_01 l0_bigint_ci_02 l0_bigint_ci_03].include?(@attribute['physicalColumnName'])))
    end

    private

    def parse_chart_metrics(params) end

    def attribute_name(name)
      attr = nil
      report_module = Export::CustomReports::Constants::Common::MODULE.find { |x| x[0] == @metrics[:module_type] }
      case report_module[3]
      when 'ticket'
        attr = Account.current.ticket_fields.find { |x| x.name == name }
      when 'cmdb'
        attr = Account.current.ci_type_fields.find { |x| x.name == name }
      when 'change'
        attr = Account.current.change_fields.find { |x| x.name == name }
      end
      attr
    end
    # rubocop:enable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  end
end
