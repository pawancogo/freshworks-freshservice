# frozen_string_literal: true

module Export::CustomReports::AttributeMapper
  class ChangeAttributeMapper < AnalyticsAttributeMapper
    def initialize
      super
      @change_report_properties = Itil::CustomReports::Change::ChangeReportProperties.new
      @change_nested_level_fields = Account.current.change_nested_fields
    end

    protected

    def attribute_association(name)
      Export::CustomReports::Constants::Change::RESOURCE_MAPPING[name.to_sym]
    end

    def module_name
      Export::CustomReports::Constants::Change::RESOURCE
    end

    def same_association(association_resource)
      association_resource == module_name
    end

    def fetch_custom_attribute(name)
      return if name.nil?
      field_entry = @change_report_properties.custom_fields.find { |x| x[:name].casecmp(name).zero? } || @change_nested_level_fields.find { |x| x[:name].casecmp(name).zero? }
      return 'INVALID_FIELD' if field_entry.nil? || field_entry&.[](:column_name).blank?
      analytics_resource = fetch_analytic_resource_attribute(field_entry[:column_name])
      analytics_resource['attributeLabel'] = field_entry.label
      analytics_resource
    end
  end
end
