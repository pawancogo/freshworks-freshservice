# frozen_string_literal: true
class TaskForm < ApplicationRecord
  include FormService::CustomFieldConfig
  include ::Formserv::Form
  include LookupFields::Constants
  # include ::InstanceManagementConcerns::SandboxConcern # sync_global_ws_data reverse sync of sandbox
  include LookupFields::LegacyConstants
  include Cache::Memcache::TaskForm
  include ::FormFieldConcerns::FormConfiguration
  belongs_to_account

  self.primary_key = :id
  # handle_sandbox_operation
  formserv_configs form: :task_form

  attr_accessor :name, :active

  acts_as_form field_class: 'Itil::ItTaskFormField',
  form_id: 'it_task_form_id',
  legacy_field_types_support: true,
  custom_legacy_field_types: FS_CUSTOM_LEGACY_FIELD_TYPES

  belongs_to :task, class_name: 'Itil::ItTask', inverse_of: :task_form

  # as the form is already created by Journey Service, no need to do field save in formserv
  after_save :fields_save, unless: -> { transaction_include_any_action?([:create]) }

  JOURNEY_TASK_FORM = 'Journey Task Form'.freeze
  PLAIN_TASK = :task
  FORM_TASK = :form

  # module id is part of service form, in our usecase made it default
  # IT_TASK_MODULE_WITH_TASKABLE_TYPES is not defined for the task list
  def module_id
    FormService::Constants::FORM_MODULES[:journey_task]
  end

  def active_custom_fields
    active_fields.select(&:custom?)
  end
  # parent module is used in ::InstanceManagementConcerns::SandboxConcern
  # def parent_module # need to check on this ?for moduleid type as
  #   FormService::Constants::FORM_MODULES.key(module_id)
  # end

  # FormConfiguration is expecting this method to be present in populate_field_configurations, config_field_module_type
  def config_field_module_type

  end

  def name
    JOURNEY_TASK_FORM
  end

  def active_custom_fields
    active_fields.select(&:custom?)
  end

  def custom_dropdown_fields
    custom_fields.select { |cf| cf.field_type == :custom_dropdown }
  end

  def custom_dropdown_field_choices
    custom_dropdown_fields.each_with_object({}) { |f, res|  res[f.name] = f.choices.map(&:id) }
  end

  def custom_lookup_fields
    custom_dropdown_fields.select(&:all_lookup_field?)
  end

  def custom_multiselect_checkbox_choices
    active_custom_fields.select { |cf| cf.field_type == :custom_multi_select_checkbox }.each_with_object({}) { |f, res| res[f.name] = f.choices.map(&:id) }
  end

  def custom_multiselect_drop_down_choices
    active_custom_fields.select { |cf| cf.field_type == :custom_multi_select_dropdown }.each_with_object({}) { |f, res| res[f.name] = f.choices.map(&:id) }
  end

  def fields
    return @fields = [] if service_form_id.blank?
    return @fields if @fields.present?

    cached_fields = fetch_task_form_fields
    cached_fields.present? ? fields_initialize(false, cached_fields.deep_symbolize_keys) : fields_initialize
    @fields
  end

  def attachment_fields
    flat_fields.select(&:attachment_field?)
  end

  def existing_attachment_fields
    flat_fields.each_with_object({}) { |field, hash| hash[field.column_name] = field.id if field.attachment_field? && !field.column_name.nil? }
  end
end
