# frozen_string_literal: true
class Cmdb::ApplicationForm < ServiceForm
  include FormService::CustomFieldConfig
  include ::Formserv::FormFieldCentralMethods
  include ::UtilityConcerns::CentralService
  include ::FormFieldConcerns::FormConfiguration

  belongs_to :account
  xss_sanitize only: [:name, :service_form_id], plain_sanitizer: [:name, :service_form_id]

  formserv_configs form: :cmdb_application
  after_commit :clear_custom_fields_cache

  CUSTOM_METADATA_VALUES = {}

  FORM_OPTIONS = {
    unique_attributes: 'name, label'
  }.freeze

  def default_fields
    active_fields.select { |cf| !cf.custom? }
  end

  def field_to_column
    account.memoize_results(:@name_to_column_name) do
      custom_fields.each_with_object({}) do |field, field_to_column|
        field_to_column[field.name] = field.column_name
      end
    end
  end

  acts_as_form field_class: 'Cmdb::ApplicationFormField',
               form_id: 'application_form_id',
               legacy_field_types_support: true,
               custom_legacy_field_types: FS_CUSTOM_LEGACY_FIELD_TYPES

  def field_id_to_column_name
    @field_id_to_column_name ||= custom_dropdown_fields.each_with_object({}) { |f, res|  res[f.id] = f.column_name }
  end

  private

  def config_field_module_type
    :SoftwareFieldConfiguration
  end

  def clear_custom_fields_cache
    account.clear_cmdb_application_custom_fields_from_cache
  end
end
