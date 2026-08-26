# frozen_string_literal: true
module Task::ItTaskFieldsConcern
  extend ActiveSupport::Concern

  include GlobalOnlyModuleValidationConcern
  include FormService::ControllerMethods
  include FormService::Formula::Utils
  include FormServiceControllerMethods
  include DefaultLocaleConcern
  include FormService::Attachment::Utils

  def self.included(base)
    base.skip_before_action :load_object
    base.before_action :set_current_workspace
    base.before_action :validate_params, only: [:update]
  end

  def validate_params
    return if params[cname].blank?

    validation = Itil::ItTaskFieldsValidation.new(params, scoper, cname: cname)

    return if validation.valid?(action_name)

    render_task_field_errors(validation.errors)
    return
  end

  def sanitize_params
    return if params[cname].blank?

    fields = parsed_fields_for_sanitize
    return if fields.blank?

    sanitize_formula_field_expressions(fields)
    fields.each { |field| sanitize_field_by_type(field) }
    params[cname] = fields.to_json
  end

  def index
    options = { view: view_name, root: view_root, meta: {} }
    options.merge!({ meta: default_due_by }) if ember_source?# temp change till we move business calendar logic to FE ember utils
    options[:meta][:ola_enabled] = Account.current.ola_policy_enabled?(parent_module.to_s)
    options[:meta][:field_limit_by_type] = task_field_limit_by_type if private_api?
    options[:include_deleted_choices] = true if params.dig('include_deleted_choices')
    render_view(blueprint, active_fields , 200, options)
  end

  def update
    super
    CustomTranslate.mark_outdated!
  end

  private

  def parsed_fields_for_sanitize
    raw = params[cname]
    return [] if raw.blank?

    raw.is_a?(String) ? JSON.parse(raw) : raw
  rescue JSON::ParserError => e
    Rails.logger.error("Failed to parse task fields JSON: #{e.message}")
    []
  end

  # Single-pass per-field sanitization, matching catalog item's parse_fields pattern.
  # sanitize_formula_field_expressions is called separately (needs full array for cross-references).
  def sanitize_field_by_type(field)
    if formula_field?(field)
      sanitize_help_text(field)
      field['field_options'].delete('expression_details')
      field['field_options'].delete(:expression_details)
    elsif attachment_field?(field)
      sanitize_attachment_types(field)
    end
  end

  def view_root
    "#{parent_module}_task_fields".to_sym
  end

  def scoper
    current_account.send("#{parent_module}_task_form")
  end

  def active_fields
    scoper.active_fields.select { |f| f.visible == true }
  end

  # Similar to CatalogFieldLimitsHelper#calculate_catalog_item_field_limits - adds custom_formula limit
  def task_field_limit_by_type
    custom_fields = active_fields.select { |field| !field.default }
    limits = get_fields_count(custom_fields, scoper.class)
    return limits unless formula_or_attachment_field_supported?

    formula_limit = Itil::ItTaskFormField::FORMULA_FIELD_LIMIT - custom_fields.count(&:formula_field?)
    attachment_limit = Itil::ItTaskFormField::ATTACHMENT_FIELD_LIMIT - custom_fields.count(&:attachment_field?)
    limits.merge('custom_formula' => formula_limit, 'custom_attachment' => attachment_limit)
  end

  def get_field_db_column_type(field_type, default_db_column_type, klass)
    klass::CUSTOM_FIELD_DB_COLUMN_TYPE_OVERRIDES[field_type] || default_db_column_type
  end

  def formula_or_attachment_field_supported?
    Account.current.features_included?(:formula_attachment_fields) &&
      Account.current.itsm_task_new_field_types?
  end

  def blueprint
    Itil::ItTaskFormFieldBlueprint
  end

  def default_field_labels
    @result ||= Itil::ItTaskFormField::FIELD_NAME_TO_TRANSLATION.values.each_with_object([]) do |translated_values, result_arr|
      result_arr << I18n.t(translated_values)
    end
    @result.to_set
  end

  def update_form_meta
  end

  def validate_filter_params
    super([:include_deleted_choices])
  end

  def customize_param_hook(field_param)
    if (field_param[:name].nil? && field_param[:label].parameterize('_').blank?) || field_param[:name] == 'cf_'
      field_param[:name] = "cf_#{(Time.now.to_f * 1000000).to_i.to_s}"
    end
    return unless field_param[:default] && default_field_labels.include?(field_param[:label]) && field_param[:action] == 'delete' # double checking to avoid injection
    field_param[:deleted] = false # we are not allowing to delete default fields
    field_param[:action] = 'update'
  end

  def customize_name_hook(field_param)
  end

  def render_task_field_errors(errors)
    error_messages = errors.respond_to?(:to_a) ? errors.to_a : Array(errors)
    render_service_errors({ error_msg: error_messages }, 400)
  end

  def view_name
    private_api? ? :private_api : :public_api
  end

  def default_due_by# suggests due_by value for new task form based on acc business calendar configs
    { due_time: Time.end_of_workday(Time.roll_forward(1.day.from_now)) }
  end
end
