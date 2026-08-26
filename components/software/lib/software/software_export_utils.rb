# frozen_string_literal: true
module Software::SoftwareExportUtils
  def self.department_label_translation_key
    Account.current.features_included?(:msp_plugin) ? 'problem_fields.fields.department_msp' : 'user.department'
  end
  
   def self.application_csv_headers
    [
      {label: I18n.t("export_data.fields.sam.application.name"), value: "name"},
      {label: I18n.t("export_data.fields.sam.application.description"), value: "description"},
      {label: I18n.t("export_data.fields.sam.application.workspace"), value: "workspace_name"},
      {label: I18n.t("export_data.fields.sam.application.status"), value: "status_name"},
      {label: I18n.t("export_data.fields.sam.application.type"), value: "type_name"},
      {label: I18n.t("export_data.fields.sam.application.category"), value: "category_name"},
      {label: I18n.t("export_data.fields.sam.application.publisher"), value: "manufacturer_name"},
      {label: I18n.t("export_data.fields.sam.application.installation_count"), value: "installation_count"},
      {label: I18n.t("export_data.fields.sam.application.user_count"), value: "users_count"},
      {label: I18n.t('export_data.fields.sam.application.contract_value'), value: 'contract_value'},
      {label: I18n.t("export_data.fields.sam.application.managed_by_email"), value: "manager_email"},
      {label: I18n.t("export_data.fields.sam.application.notes"), value: "notes"},
      {label: I18n.t('export_data.fields.sam.application.sources'), value: 'source_names'},
      {label: I18n.t('cmdb.labels.created_at'), value: 'created_at'},
      {label: I18n.t('cmdb.labels.updated_at'), value: 'updated_at'}
    ]
   end

   def self.asset_installation_csv_headers
    [
      {label: I18n.t("export_data.fields.sam.application.name"), value: "application_name"},
      {label: I18n.t("export_data.fields.sam.application.status"), value: "application_status_name"},
      {label: I18n.t("export_data.fields.sam.application_installation.version"), value: "application_version"},
      {label: I18n.t("export_data.fields.sam.application_installation.installation_path"), value: "installation_path"},
      {label: I18n.t("export_data.fields.sam.application_installation.installation_date"), value: "installed_date"}
    ]
   end

   def self.application_user_csv_headers
    [
      {label: I18n.t("export_data.fields.sam.application_user.user_name"), value: "user_name"},
      {label: I18n.t("export_data.fields.sam.application_user.user_email"), value: "user_email"},
      {label: I18n.t(department_label_translation_key), value: "user_department_name"},
      {label: I18n.t("export_data.fields.sam.application_user.first_used"), value: "first_used"},
      {label: I18n.t("export_data.fields.sam.application_user.last_used"), value: "last_used"},
      {label: I18n.t("export_data.fields.sam.application.sources"), value: "source_names"},
      {label: I18n.t("export_data.fields.sam.application_user.assigned_on"), value: "allocated_date"},
      {label: I18n.t("cmdb.contract.name"), value: "license_name"},
      {label: I18n.t("state"), value: "user_state"}

    ]
   end

  def self.microsoft_365_application_user_csv_headers
    [
      {label: I18n.t("export_data.fields.sam.application_user.direct_integration_fields.m365.license_type"), value: "license_type"},
      {label: I18n.t("export_data.fields.sam.application_user.direct_integration_fields.m365.device_activations"), value: "device_activations"}
    ]
  end

  def self.application_user_usage_percentage_field_csv_headers
    [
      {label: I18n.t("export_data.fields.sam.application_user.usage_percentage"), value: "usage_percentage"}
    ]
  end

  def self.application_user_additional_fields_csv_headers(app_name)
    fields = Software::ApplicationUserConstants::DI_USER_USAGE_COLUMNS_BY_APP_NAME[app_name]
    return [] if fields.blank?
    fields.map do |field|
      { label: I18n.t("export_data.fields.sam.application_user.saas_integration_fields.#{app_name.parameterize('_')}.#{field}"), value: field, user_additional_field: true }
    end
  end

   def self.application_installation_csv_headers
    [
      { label: I18n.t("export_data.fields.sam.application_installation.device_name"), value: "device_name" },
      { label: I18n.t("export_data.fields.sam.application_installation.version"), value: "application_version" },
      { label: I18n.t("export_data.fields.sam.application_user.user_name"), value: "device_used_by" },
      { label: I18n.t("export_data.fields.sam.application_user.user_email"), value: "device_used_by_email" },
      { label: I18n.t(department_label_translation_key), value: "device_department_name" },
      { label: I18n.t("export_data.fields.sam.application_installation.installation_date"), value: "installed_date" },
      { label: I18n.t("export_data.fields.sam.application_installation.installation_path"), value: "installation_path" }
    ]
   end

 end
