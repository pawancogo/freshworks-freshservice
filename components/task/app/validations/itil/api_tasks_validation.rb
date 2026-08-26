# frozen_string_literal: true
class Itil::ApiTasksValidation < ApiValidation
  include WorkloadFieldsValidation

  DEFAULT_FIELD_VALIDATIONS = {
    description: { data_type: { rules: String, allow_nil: false }, custom_length: { maximum: ApiConstants::MAX_LENGTH_TEXT } },
    notify_before: { custom_numericality: { allow_nil: true, greater_than: -1, ignore_string: :allow_string_param }, custom_inclusion: { in: Itil::ItTask::NOTIFY_TIME_KEY_BY_TOKEN.values } },
    owner_id: { custom_numericality: { allow_nil: true, allow_blank: true, only_integer: true, greater_than: 0, ignore_string: :allow_string_param } },
    group_id: { custom_numericality: { allow_nil: true, allow_blank: true, only_integer: true, greater_than: 0, ignore_string: :allow_string_param } },
  }

  attr_accessor :title,  :user_id, :description, :owner_id, :group_id, :due_date, :status, :notify_before, :custom_fields, :add_to_google, :workspace_id, :task_parent_mod, :item, :workspace_dropdown_choices, :public_api, :additional_data
  validates :title, data_type: { rules: String, allow_nil: false }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :description, :notify_before, :due_date, :owner_id, :group_id, default_field: {
    required_fields: proc { |x| x.required_default_fields },
    field_validations: DEFAULT_FIELD_VALIDATIONS
  }
  validates :status, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
  validates :due_date, data_type: { allow_nil: true, allow_blank: true, rules: String, message: :invalid_date_params, code: :invalid_date_params }, date_time: { allow_nil: true, allow_blank: true, code: :invalid_date_params, message: :invalid_date_params }
  validates :custom_fields, data_type: { rules: Hash }
  validates :custom_fields, custom_field: { custom_fields: {
    validatable_custom_fields: proc { |x| x.task_fields },
    required_based_on_status: proc { |x| x.required_based_on_status? },
    drop_down_choices: proc { |x| x.get_choices },
    multiselect_checkbox_choices: proc(&:multiselect_checkbox_choices),
    validatable_lookup_fields: proc(&:custom_lookup_fields),
    multiselect_drop_down_choices: proc(&:multiselect_drop_down_choices),
    required_attribute: :required_for_create,
    ignore_string: :allow_string_param
  }}
  validates :add_to_google, data_type: { rules: 'Boolean', ignore_string: :allow_string_param }
  validates :workspace_id, default_field: {
    required_fields: proc { |x| [x.workspace_field] },
    field_validations: {
      workspace_id: {
        custom_numericality: { allow_nil: false, greater_than: -1, ignore_string: :allow_string_param },
        custom_inclusion: { in: proc { |x| x.workspace_dropdown_choices }, ignore_string: :allow_string_param }
      }
    }
  }, if: :validate_workspace_field?

  CHECK_PARAMS_SET_FIELDS = ( %w( custom_fields ) ).freeze

  def initialize(request_params, item = nil, opts = {})
    @options = opts
    string_param = @options[:string_request_params] || false
    super(request_params, item, string_param)
    set_task_validation_params(item, request_params)
    # TODO: Try to populate "item" for create action and use "@workspace = item.workspace instead of the below line"
    # This is not done currently because item will be nil during create action.
    # When trying to do assign_protected before the validate_aprams it causes a cyclic dependency.
    @public_api = @options[:request_type].eql?(:v2_api) && @options[:private_api?].eql?(false)
    @workspace = Account.current.workspaces_from_cache_by_display_ids[@workspace_id]
    @workspace_dropdown_choices = Workspace.dropdown_choices_by_privilege.map { |ws_data| ws_data[1] }
  end

  def required_default_fields
    closure_status = required_based_on_status?
    task_form.default_fields.select do |task_form_field|
      next if task_form_field.name.eql?('due_date') && ((item && item.ola_policy.present? && !!item.manual_ola == false) || Account.current.ola_policy_enabled?(@task_parent_mod.split('_').first))
      (task_form_field.required_for_create || (task_form_field.required_for_closure && closure_status))
    end
  end

  def task_fields
    task_form.active_custom_fields.reject(&:formula_field?)
  end

  def required_based_on_status?
    Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed] == status.to_i
  end

  def get_choices
    task_form.custom_dropdown_field_choices
  end

  def multiselect_checkbox_choices
    task_form.try(:custom_multiselect_checkbox_choices)
  end

  def multiselect_drop_down_choices
    task_form.try(:custom_multiselect_drop_down_choices)
  end

  def custom_lookup_fields
    task_form.try(:custom_lookup_fields) || []
  end

  def workspace_field
    task_form.default_fields.detect { |x| x.name.eql?(FormService::ItTaskFields::DEFAULT_WORKSPACE_FIELD[:name]) }
  end

  def validate_workspace_field?
    workspace_field.present? && @workspace_id.present?
  end

  def task_form
    return @item&.custom_form || TaskForm.new if @task_parent_mod.eql?('journey_task')

    Account.current.send("#{@task_parent_mod}_form")
  end

  private

  def set_task_validation_params(item, request_params)
    @item = item
    @description ||= '' if !request_params.key?(:description) # skip allow_nil validation on task desc update
    @task_parent_mod = request_params.delete(:task_parent_mod)
    set_custom_fields_params(item, request_params)
    @skip_validate_agent_group = (request_params['group_id'].nil? or request_params['group_id'] == item&.group_id) && (request_params['owner_id'].nil? or request_params['owner_id'] == item&.owner_id)
  end

  def set_custom_fields_params(item, request_params)
    check_params_set(request_params[:custom_fields]) if ParamsHelper.hash_like?(request_params[:custom_fields])
    fill_custom_fields(request_params, item.custom_field) if item&.custom_field.present?
  end
end
