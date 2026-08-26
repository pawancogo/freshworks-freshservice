# frozen_string_literal: true
module Software
  module ExportColumnsProviderTestHelper
    def software_export_columns(columns_to_exclude = [])
      default_columns = Software::SoftwareExportUtils.application_csv_headers
      default_columns.reject! { |f| columns_to_exclude.include?(f[:value]) }
      {
        default_fields: default_columns,
        custom_fields: software_custom_fields
      }
    end

    def software_custom_fields
      @account.cmdb_application_form.active_custom_fields.map do |field|
        {
        label: field.label,
        value: field.name,
        type: field.type,
        choices: field.choices.each_with_object({}) { |choice, obj| obj[choice.id] = choice.value }
        }
      end
    end

    def software_installation_export_columns(columns_to_exclude = [])
      default_columns = Software::SoftwareExportUtils.application_installation_csv_headers
      default_columns.reject! { |f| columns_to_exclude.include?(f[:value]) }
      {
        default_fields: default_columns,
        custom_fields: []
      }
    end

    def asset_installation_export_columns(columns_to_exclude = [])
      default_columns = Software::SoftwareExportUtils.asset_installation_csv_headers
      default_columns.reject! { |f| columns_to_exclude.include?(f[:value]) }
      {
        default_fields: default_columns,
        custom_fields: []
      }
    end

    def software_user_export_columns(columns_to_exclude = [], application_lookup_name)
      default_columns = Software::SoftwareExportUtils.application_user_csv_headers
      default_columns += Software::SoftwareExportUtils.application_user_usage_percentage_field_csv_headers if @account.saas_management_enabled?
      default_columns += ( application_lookup_name.eql?('microsoft 365') ? Software::SoftwareExportUtils.microsoft_365_application_user_csv_headers : Software::SoftwareExportUtils.application_user_additional_fields_csv_headers(application_lookup_name)  ) if application_lookup_name.present?
      default_columns.reject! { |f| columns_to_exclude.include?(f[:value]) }
      {
        default_fields: default_columns,
        custom_fields: []
      }
    end
  end
end
