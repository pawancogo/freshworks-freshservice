# frozen_string_literal: true
class Itil::ItTaskFormField
  include ::Formserv::FormField
  include ::Formserv::CentralService

  inherits_field field_choice_class: 'Itil::ItTaskFormFieldChoice', form_id: 'it_task_form_id'
  include LookupFields::LegacyConstants
  include LookupFields::Constants
  include ::Formserv::FormFieldOverridableMethods
  include ::FormFieldConcerns::FieldConfiguration
  include ::Formserv::Attachment::FieldMethods
  include Formserv::Formula::FieldMethods
  include Itil::TaskFormulaFieldMethods
  include Formserv::FieldOptionsHelper

  ATTACHMENT_FIELD_LIMIT = 10
  ATTACHMENT_COL_PREFIX = 'gf_attachment_'.freeze
  FORMULA_FIELD_LIMIT = 5

  # Valid field types for create - use FS_CUSTOM_LEGACY_FIELD_TYPES from form config (same source as ItTaskForm)
  # Excludes custom_number like Catalog::ItemFormField
  VALID_FIELD_TYPES = (
    Itil::ItTaskForm::FS_CUSTOM_LEGACY_FIELD_TYPES.map { |arr| arr[2] } -
    [LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_number]]
  ).freeze

  alias required_for_agent required
  alias_method :field_name, :name

  include Itil::ItTaskStatusConcern
  before_save :trim_label, if: Proc.new { label.length > 255 }
  after_save :hard_delete, if: :deleted?

  # used to populate dependencies for im_dependency_population
  attr_accessor :populate_config

  central_publishable central_target: :it_task_field, blueprint: Itil::ItTaskFormFieldBlueprint, formserv: true

  # Default operands for formula expressions (used in process_formula_operands for API expression_details)
  # Note: description (Note field) is intentionally excluded — paragraph/rich-text fields
  # are not valid formula operands, matching catalog item behavior.
  DEFAULT_FORMULA_OPERANDS = %w[
    title status owner_id group_id notify_before
    due_date planned_start_date planned_end_date planned_effort workspace_id
  ].freeze

  # Field type metadata for each default operand — used by TaskFormulaPlaceholdersHelper
  # to populate the formula expression builder UI.
  DEFAULT_OPERAND_FIELD_TYPES = {
    'title'              => 'text',
    'status'             => 'dropdown',
    'owner_id'           => 'dropdown',
    'group_id'           => 'dropdown',
    'notify_before'      => 'dropdown',
    'due_date'           => 'date_time',
    'planned_start_date' => 'date_time',
    'planned_end_date'   => 'date_time',
    'planned_effort'     => 'text',
    'workspace_id'       => 'dropdown'
  }.freeze

  FIELD_NAME_TO_TRANSLATION = {
    title: 'itil.task.title',
    description: 'itil.task.note',
    status: 'ticket.status',
    owner_id: 'itil.task.assign_to',
    group_id: 'ticket.group',
    notify_before: 'itil.task.notify_before',
    due_date: 'itil.task.due_date',
    planned_start_date: 'itil.task.planned_start_date',
    planned_end_date: 'itil.task.planned_end_date',
    planned_effort: 'itil.task.planned_effort',
    workspace_id: 'ticket_fields.fields.workspace_id'
  }.freeze

  FIELD_CHOICES_TO_TRANSLATION = {
    'open': 'itil.it_tasks.open',
    'in_progress': 'itil.it_tasks.in_progress',
    'completed': 'itil.it_tasks.completed',
    'blocked': 'blocked',
    'never': 'never',
    '15_minutes': 'fifteenminutes',
    '30_minutes': 'thirtyminutes',
    '45_minutes': 'fortyfiveminutes',
    '1_hour': 'onehour',
    '2_hours': 'two'
  }

  def label
    if name.blank? || (name =~ /^cf/) || custom?
      @label
    else
      CustomTranslate.by_strategy(FIELD_NAME_TO_TRANSLATION[name.to_sym])
    end
  end

  def translated_label
    custom? ? CustomTranslate.label(@label) : label
  end

  def placeholder
    @placeholder
  end

  def as_json(options = {})
    result_hash = super
    apply_field_options_for_api_to_json(result_hash, options) if building_field_options_for_api?(options)
    result_hash
  end

  def required_for_create
    field_options[:required_for_create].eql?('true') ? true : false
  end

  def required_for_closure
    field_options[:required_for_closure].eql?('true') ? true : false
  end

  def date_only?
    (field_type.eql?(:custom_date) && field_options['date_only']&.eql?('true')) ? true : false
  end

  def hard_delete
    super({ mod: parent_module.to_s, klass: 'Itil::ItTaskFieldData', klass_text_field: 'Itil::ItTaskTextFieldData' })
  end

  def choices_id_to_value
    @choices_id_to_value ||= choices.each_with_object({}) { |choice, res| res[choice.id.to_i] = choice.value }
  end

  def choices_value_to_id
    @choices_value_to_id ||= choices_id_to_value.invert
  end

  def config_module_type
    :"#{FormService::Constants::ID_TO_TASK_FORM_MAP[_parent_form.module_id].to_s.camelize}FieldConfiguration"
  end

  def im_required
    (field_type == :custom_dropdown && choices.present?) ? true : false
  end

  # overridden
  def choices
    (super || []).each do |choice|
      choice.service_form_id = _parent_form.service_form_id
      choice.module_id = _parent_form.module_id
      choice.translated_value = choice.translated_value(default?)
    end
  end

  # overridden
  def choices_hash(t_flag = false, _workspace = Workspace.current)
    return {} unless field_type == :custom_dropdown

    case field_type
    when :custom_dropdown then
      case name
      when 'group_id' then
        group_choices
      when 'owner_id' then
        Workspace.bound_identifier(Workspace.current).all_agents_from_cache.each_with_object({}) { |c, hash| hash[c.user.id] = c.user.deactivated_name }
      else
        choices.each_with_object({}) { |choice, hash| hash[choice.id] = t_flag ? CustomTranslate.label(choice.value) : choice.value }
      end
    end
  end

  # overridden
  def choices_hash_with_workspace(t_flag = false, workspace = Workspace.current)
    return {} unless field_type == :custom_dropdown

    case field_type
    when :custom_dropdown then
      case name
      when 'group_id' then
        group_choices_with_workspace(workspace)
      when 'owner_id' then
        Workspace.bound_identifier(workspace).all_agents_from_cache.each_with_object({}) { |c, hash| hash[c.user.id] = c.user.deactivated_name }
      else
        choices.each_with_object({}) { |choice, hash| hash[choice.id] = t_flag ? CustomTranslate.label(choice.value) : choice.value }
      end
    end
  end

  def parent_module
    FormService::Constants::FORM_MODULES.key(_parent_form.module_id)
  end

  def field_type
    case service_field_type
      when :custom_big_number
        'custom_number'.to_sym
      when :custom_date_time
        'custom_date'.to_sym
      else
        service_field_type.to_sym
    end
  end

  def multi_select_field?
    field_type.eql?(:custom_multi_select_dropdown)
  end

  def multi_select_dropdown?
    type == LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown]
  end

  def dropdown_field?
    field_type.eql?(:custom_dropdown)
  end

  def lookup_field?
    type == LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint]
  end

  def multi_lookup_field?
    type == LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]
  end

  def attachment_field?
    type == LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment]
  end

  def data_source_label
    bo_lookup? ? data_source : DATA_SOURCES_TOKEN_BY_KEY[data_source.to_i]&.to_s
  end

  def bo_lookup?
    field_options[:data_source].to_s&.starts_with?('bo_') || false
  end

  def bo_id
    return unless bo_lookup?

    field_options.dig(:bo_id)
  end

  def data_source
    return field_options[:data_source] if bo_lookup?

    field_options[:data_source].to_i
  end

  def all_lookup_field?
    lookup_field? || multi_lookup_field?
  end

  def service_field_type
    Itil::ItTaskFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[type]
  end

  def dom_type
    field_type_key = service_field_type.to_s
    field_type_key.slice!('custom_')
    case field_type_key
      when 'date_time'
        'date'
      when 'big_number'
        'number'
      else
        field_type_key
    end
  end

  def include_deleted_choices?(options)
    status_field? && options&.key?(:include_deleted_choices)
  end

  # Override to set column_name for formula fields (Form Definition CRUD only)
  # Reuses Formserv::Formula::FieldMethods#compute_formula_column
  def populate_meta_data
    if formula_field?
      lbl_name = label.to_s.parameterize(separator: '_')
      self.name = lbl_name.present? ? "cf_#{lbl_name}" : name_with_type if name.blank?
      self.name = name_with_type if name.to_s.strip == 'cf_'
      self.column_name = compute_formula_column
      self.editable = false
    elsif attachment_field? && dedicated_attachment_columns?
      lbl_name = label.parameterize('_').tr('-', '_')
      self.name = "cf_#{lbl_name}" if name.blank?
      self.column_name = compute_attachment_column
    else
      super
    end
  end

  # Journey task forms may contain "dynamic section" fields that should behave like dependent fields.
  # Since the Formserve gem does not support validation for dynamic section fields,
  # this method treats dynamic section fields as dependent fields. for the journey task form.
  # this is a temporary solution to ensure the dynamic section fields are validated correctly for the journey task form.
  def dependent?
    return super unless journey_task?

    super || dependent_journey_section?
  rescue => e
    Rails.logger.error("dependent check failed: #{e.message}")
    super
  end

  private

  def journey_task?
    @parent_form.respond_to?(:task) && !!@parent_form.task&.journey_task?
  end

  def dedicated_attachment_columns?
    @parent_form.class.const_defined?(:CUSTOM_FIELD_DB_COLUMN_TYPE_OVERRIDES) &&
      @parent_form.class::CUSTOM_FIELD_DB_COLUMN_TYPE_OVERRIDES[:custom_attachment].present?
  end

  def dependent_journey_section?
    field_options.to_h.with_indifferent_access[:isSection].to_s == 'true'
  end

  def group_choices
    groups = WorkspaceStrategies::Scoper::Base.new(mod: :groups_from_cache, workspace: Workspace.current.try(:global_workspace?) ? nil : Workspace.current ).call
    groups.each_with_object({}) { |c, hash| hash[c.id] = CGI.escapeHTML(c.name) }
  end

  def group_choices_with_workspace(workspace = Workspace.current)
    groups = WorkspaceStrategies::Scoper::Base.new(mod: :groups_from_cache, workspace: workspace.try(:global_workspace?) ? nil : workspace ).call
    groups.each_with_object({}) { |c, hash| hash[c.id] = CGI.escapeHTML(c.name) }
  end
end
