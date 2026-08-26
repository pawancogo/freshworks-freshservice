# frozen_string_literal: true
# Define dynamic classes for TPCR modules
class Itil::ItTaskForm < ServiceForm
  include FormService::CustomFieldConfig
  include ::Formserv::FormFieldCentralMethods
  include FormService::Formula::ValidationSupport
  include ::UtilityConcerns::CentralService
  include ::InstanceManagementConcerns::SandboxConcern
  include ::Task::TaskDueDateConcern
  include ::FormFieldConcerns::FormConfiguration

  handle_sandbox_operation

  belongs_to_account
  formserv_configs form: :it_task

  after_commit :clear_form_cache

  FORM_OPTIONS = {
    unique_attributes: 'name, label',
    formula_fields_validation_type: 'weak'
  }.freeze

  CUSTOM_FIELD_DB_COLUMN_TYPE_OVERRIDES = {
    custom_attachment: :gf_attachment
  }.freeze

  TRANSFORMED_FS_CUSTOM_LEGACY_FIELD_TYPES = begin
    FS_CUSTOM_LEGACY_FIELD_TYPES.map do |arr|
      field_type = arr[0]
      (field_type == :custom_attachment && CUSTOM_FIELD_DB_COLUMN_TYPE_OVERRIDES[field_type]) ? [field_type, CUSTOM_FIELD_DB_COLUMN_TYPE_OVERRIDES[field_type], arr[2], arr[3]] : arr
    end.freeze
  end

  acts_as_form field_class: 'Itil::ItTaskFormField',
             form_id: 'it_task_form_id',
             legacy_field_types_support: true,
             custom_legacy_field_types: TRANSFORMED_FS_CUSTOM_LEGACY_FIELD_TYPES

  CUSTOM_DB_COLUMN_LIMITS = CUSTOM_DB_COLUMNS.transform_values { |info| info[:column_limits] }.freeze

  central_publishable central_target: :it_task_form, formserv: true

  def parent_module
    FormService::Constants::FORM_MODULES.key(module_id)
  end

  def custom_dropdown_field_choices
    custom_dropdown_fields.each_with_object({}) { |f, res|  res[f.name] = f.choices.map { |choice| choice.id.to_i } }
  end

  def field_id_to_column_name
    @field_id_to_column_name ||= custom_dropdown_fields.each_with_object({}) { |f, res|  res[f.id] = f.column_name }
  end

  def field_id_to_field_name
    @field_id_to_field_name ||= active_fields.each_with_object({}) { |f, res|  res[f.id] = f.name }
  end

  def mandatory_fields
    active_fields.select { |field| field.required_for_create || field.required_for_closure }
  end

  def event_fields
    select_custom_fields([:custom_url, :custom_date])
  end

  def filter_fields
    select_custom_fields([:custom_url])
  end

  def select_custom_fields(ignorable_fields)
    active_custom_fields.select { |field| !(field.field_type.in?(ignorable_fields)) }
  end

  def supported_custom_fields_in_filtering
    select_custom_fields_by_type([:custom_dropdown, :custom_date, :custom_checkbox])
  end

  def update_fields_visibility(field_names, visibility)
    field_names.each do |field_name|
      field = find_field_by(:name, field_name)
      next if field.blank?
      update_field(field.id, { visible: visibility })
      clear_form_cache
      field.central_changes = { visible: [!visibility, visibility] }
      push_field_to_central(field, :update)
    end
  end

  def all_fields_from_cache
    account.task_fields_from_cache(FormService::Constants::TASK_MODULE_ID_MAPPING[module_id])
  end

  def select_custom_fields_by_type(field_types = [])
    all_fields_from_cache.select { |field| (field.field_type.in?(field_types)) }
  end

  def field_choice(choice, field)
    return super unless field.status_field?
    super.merge!({ deleted: choice.soft_deleted?, ola_timer: choice.ola_timer_enabled?})
  end

  def choice_modified?(old_choice, choice, field)
    field.status_field? ? choice.modified?(old_choice) : (old_choice[:value] != choice.value)
  end

  def taskable_type
    FormService::Constants::IT_TASK_MODULE_WITH_TASKABLE_TYPE_HASH[module_id]
  end

  def default_dropdown_fields
    default_fields.select { |field| field.field_type == :custom_dropdown }
  end

  def fields
    @fields ||= begin
      if taskable_entity_form_name.blank?
        super
      else
        key = MemcacheKeys.key("#{taskable_entity_form_name}_form_all_fields".to_sym, Account.current.id)
        MemcacheKeys.fetch(key) { super }
      end
    end
  end

  def active_custom_fields
    active_fields.select { |field| field.custom? }
  end

  def attachment_fields
    flat_fields.select(&:attachment_field?)
  end

  def existing_attachment_fields
    flat_fields.each_with_object({}) { |field, hash| hash[field.column_name] = field.id if field.attachment_field? && !field.column_name.nil? }
  end

  private

  def clear_form_cache
    account.clear_task_fields_from_cache(FormService::Constants::TASK_MODULE_ID_MAPPING[module_id])
  end

  def taskable_entity_form_name
    FormService::Constants::FORM_MODULES.key(module_id)
  end

  def config_field_module_type
    :"#{FormService::Constants::ID_TO_TASK_FORM_MAP[module_id].to_s.camelize}FieldConfiguration"
  end
end
