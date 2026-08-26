class DepartmentForm < ApplicationRecord
  include ::InstanceManagementConcerns::SandboxConcern
  include ::UtilityConcerns::CentralService
  include ::FormFieldConcerns::FormConfiguration

  handle_sandbox_operation

  self.primary_key = :id
  self.ignored_columns = %w(description)

  belongs_to_account

  after_commit :clear_cache

  central_publishable central_target: :department_form, formserv: true

  def clear_cache
    self.account.clear_department_form_from_cache
  end

  def custom_fields
    active_fields.select{|cf| cf.custom? }
  end

  def custom_non_dropdown_fields
    custom_fields.select{|cf| cf.field_type != :custom_dropdown }
  end

  def custom_dropdown_fields
    custom_fields.select{|cf| cf.field_type == :custom_dropdown }
  end

  def custom_date_fields
    custom_fields.select { |cf| cf.field_type == :custom_date_time }
  end

  def custom_dropdown_field_choices
    custom_dropdown_fields.map { |x| [x.name.to_sym,x.choices.map(&:value)] }.to_h
  end

  def custom_checkbox_fields
    custom_fields.select { |cf| cf.field_type == :custom_checkbox }
  end
  
  CUSTOM_DB_COLUMNS = {
    varchar_255: { column_name: 'cf_str',      column_limits: 50 },
    integer_11:  { column_name: 'cf_int',      column_limits: 20 },
    date_time:   { column_name: 'cf_date',     column_limits: 10 },
    tiny_int_1:  { column_name: 'cf_boolean',  column_limits: 10 },
    text:        { column_name: 'cf_text',     column_limits: 10 }
  }.freeze

  CUSTOM_FIELDS_SUPPORTED = [
    :custom_text,
    :custom_dropdown,
    :custom_email,
    :custom_phone_number,
    :custom_checkbox,
    :custom_paragraph,
    :custom_date_time,
    :custom_number,
    :custom_url_set,
    :custom_url,
    :custom_attachment,
    :custom_radio
  ].freeze

  CUSTOM_METADATA_VALUES = {}

  FORM_OPTIONS = {
    unique_attributes: 'name, label'
  }.freeze

  acts_as_form field_class: 'DepartmentFormField',
               form_id: 'department_form_id',
               legacy_field_types_support: true

  include ::Formserv::FormFieldCentralMethods

  def custom_field_aliases
    @department_custom_field_aliases ||= begin
                                           active_fields.select { |field| field.custom == true }.map(&:name)
                                         end
  end

  def im_required
    (field_type == :custom_dropdown) ? true : false
  end

  private

  def config_field_module_type
    :DepartmentFieldConfiguration
  end
end
