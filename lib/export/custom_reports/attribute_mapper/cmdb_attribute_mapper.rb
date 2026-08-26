# frozen_string_literal: true

module Export::CustomReports::AttributeMapper
  class CmdbAttributeMapper < AnalyticsAttributeMapper
    def initialize
      super()
      @cmdb_report_properties = Itil::CustomReports::Cmdb::CmdbReportProperties.new
      @cmdb_level_fields = Account.current.ci_type_fields
      @cmdb_nested_level_fields = Account.current.nested_fields
    end

    def attribute_association(name)
      Export::CustomReports::Constants::Asset::RESOURCE_MAPPING[name]
    end

    def module_name
      Export::CustomReports::Constants::Asset::RESOURCE
    end

    def same_association(association_resource)
      association_resource == module_name
    end

    def fetch_custom_attribute(name)
      return if name.nil? || Export::CustomReports::Constants::Asset::CMDB_DEFAULT_FIELDS.include?(name)
      field_entry = @cmdb_level_fields.find { |x| x[:name].casecmp(name).zero? } || @cmdb_nested_level_fields.find { |x| x[:name].casecmp(name).zero? }
      return 'INVALID_FIELD' if field_entry.nil? || field_entry&.[](:table_name).blank?
      name = convert_entry_to_analytic_entry(field_entry)
      analytics_resource = fetch_analytic_resource_attribute(name)
      analytics_resource['attributeLabel'] = field_entry.label
      analytics_resource
    end

    def convert_entry_to_analytic_entry(entry)
      return if entry.nil? || entry&.[](:table_name).blank?
      level = Export::CustomReports::Constants::Asset::TABLE_NAME_TO_LEVEL[entry[:table_name]]
      "l#{level.to_s}_#{entry[:column_name]}"
    end
  end
end
