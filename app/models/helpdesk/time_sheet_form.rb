# frozen_string_literal: true
class Helpdesk::TimeSheetForm < ServiceForm
  include FormService::CustomFieldConfig
  include ::Formserv::FormFieldCentralMethods
  include ::UtilityConcerns::CentralService

  belongs_to :account
  formserv_configs form: :time_sheet

  FORM_OPTIONS = {
  unique_attributes: 'name, label'
  }.freeze

  acts_as_form field_class: 'Helpdesk::TimeSheetFormField',
             form_id: 'time_sheet_form_id',
             legacy_field_types_support: true,
             custom_legacy_field_types: FS_CUSTOM_LEGACY_FIELD_TYPES

  central_publishable central_target: :time_sheet_form, formserv: true

  def custom_dropdown_field_choices
    custom_dropdown_fields.each_with_object({}) { |f, res|  res[f.name] = f.choices.map { |choice| choice.id.to_i } }
  end

  def field_id_to_column_name
    @field_id_to_column_name ||= custom_dropdown_fields.each_with_object({}) { |f, res|  res[f.id] = f.column_name }
  end

  def custom_date_only_fields
    @custom_date_only_fields ||= custom_fields.each_with_object({}) { |f, hsh| hsh[f.column_name] = f.date_only? }
  end
end
