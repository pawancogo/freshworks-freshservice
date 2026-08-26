# frozen_string_literal: true
class Change::ApiValidation < ApiValidation
  include Itil::ItilValidationHelper
  include Itil::AttachmentValidation
  include WorkloadFieldsValidation
  include TimestampFieldsValidationConcern
  include GlobalWorkspaceConcern

  MANDATORY_FIELD_ARRAY = [:requester_id, :email].freeze
  MANDATORY_FIELD_STRING = MANDATORY_FIELD_ARRAY.join(', ').freeze
  CHECK_PARAMS_SET_FIELDS = ( MANDATORY_FIELD_ARRAY.map(&:to_s) +
                              %w(subject description department
                              custom_fields category sub_category item_category due_by)
                              ).freeze
  attr_accessor :name, :description, :subject, :department, :impact, :cust_fields, :agent, :risk,
                :status, :status_ids,  :priority, :change_type, :change_type_ids, :requester_id, :email, :group, :item,
                :cc_emails, :custom_fields, :default_fields, :release_id,
                :project_id, :attachments, :change_impact_attachments, :change_reason_attachments, :change_plan_attachments,
                :reason_for_change_attachments, :rollout_plan_attachments, :backout_plan_attachments, :category,
                :sub_category, :item_category, :change_window, :assets, :cloud_attachments, :shared_attachments,
                :workspace_id, :workspace_ids, :due_by, :ember_source, :request_params, :skip_lifecycle_validation

  # required default fields based on status
  DEFAULT_FIELD_VALIDATIONS_STATUS =
  {
    priority: {custom_inclusion: { in: Itil::ChangeConstants::PRIORITY_TOKEN_BY_KEY.keys, ignore_string: :allow_string_param, detect_type: true }},
    change_type: {custom_inclusion: { in: proc {|x| x.change_type_ids}, ignore_string: :allow_string_param, detect_type: true }},
    impact: {custom_inclusion: { in: Itil::ChangeConstants::IMPACT_TOKEN_BY_KEY.keys, ignore_string: :allow_string_param, detect_type: true }},
    risk: {custom_inclusion: { in: Itil::ChangeConstants::RISK_TOKEN_BY_KEY.keys, ignore_string: :allow_string_param, detect_type: true}},
    subject: {data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }},
    agent: {custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }},
    group: {custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }},
    department:{custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param, allow_nil: true }},
    planned_start_date: {data_type: {rules: String, message: :invalid_date_params}},
    planned_end_date: {data_type: {rules: String, message: :invalid_date_params}},
    change_window: { custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param, allow_nil: true }},
    description: { data_type: { rules: String } },
    category: { data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } },
    sub_category: { data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } },
    item_category: { data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } },
    planned_effort: { data_type: { rules: String, allow_nil: true } }
  }.freeze

  alias_attribute :type, :change_type
  alias_attribute :group_id, :group
  alias_attribute :department_id, :department
  alias_attribute :owner_id, :agent
  alias_attribute :agent_id, :agent
  alias_attribute :change_window_id, :change_window

  validates :change_impact_attachments, :reason_for_change_attachments, :rollout_plan_attachments, :backout_plan_attachments,
    data_type: { rules: Array, allow_nil: true }, array: { data_type: { rules: ApiConstants::UPLOADED_FILE_TYPE, allow_nil: true } }

  validates :change_impact_attachments, :reason_for_change_attachments, :rollout_plan_attachments, :backout_plan_attachments,
  file_size:  {
    max: proc { AccountConstants.max_attachment_size_bytes },
    base_size: proc { |x| ValidationHelper.attachment_size(x.item) }
  }
  validates :requester_id, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: true, ignore_string: :allow_string_param  }
  validates :email, custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address', allow_nil: true }
  validates :email, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :cc_emails, data_type: { rules: Array }, array: { custom_format: { with: ApiConstants::EMAIL_VALIDATOR, allow_nil: true, accepted: :'valid email address' } }
  validates :project_id, :release_id, numericality: { greater_than: 0, only_integer: true, allow_nil: true }
  validates :assets, data_type: { rules: Array }, allow_nil: true, array: { data_type: { rules: Integer } }
  # default category validations
  validates :category, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :sub_category, data_type: { rules: String, allow_nil: true  }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :item_category, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :planned_effort, custom_format: { with: ApiConstants::DURATION_REGEX, allow_nil: true, message: :invalid_effort_format }

  validates :custom_fields, data_type: { rules: Hash }
  validates :shared_attachments, data_type: { rules: Array, allow_nil: true }, if: :private_api?
  validate :validate_shared_attachments, if: -> { private_api? && shared_attachments.present? && errors[:shared_attachments].blank? }

  validates :custom_fields, itil_change_field: { custom_fields:
                                                 {
                                                   validatable_custom_fields: proc { |x| x.custom_non_dropdown_fields },
                                                   validatable_multi_select_fields: proc { |x| x.custom_multi_select_fields },
                                                   validatable_lookup_fields: proc { |x| x.custom_lookup_fields },
                                                   required_based_on_status: proc { |x| x.required_based_on_status? },
                                                   required_attribute: :required,
                                                   ignore_string: :allow_string_param,
                                                   validation_context: :validation_context
                                                 }
                                                 }
  # validating required default fields
  validates :change_type, :subject, :priority, :impact, :department, :risk, :group, :agent,
    :category, :sub_category, :item_category, :change_window, :description,
    :planned_end_date, :planned_start_date, :planned_effort, default_field: {
      required_fields: proc { |x| x.required_default_fields },
      field_validations: proc { |x| x.default_field_validations }
  }
  validates :workspace_id, default_field:
    {
      required_fields: proc { |x| x.required_default_fields },
      field_validations: { workspace_id: { custom_inclusion: { in: proc { |x| x.workspace_ids }, ignore_string: :allow_string_param, detect_type: true } } }
    }, if: -> { Account.current.multi_workspace_mode? }

  # Cannot create a new change without status, either initial status of matching lifecycle will be added Or "Open" by default, so non mandating it.
  # Todo: should follow the same across :priority, :impact, :risk and ticket fields too.
  validates :status, custom_inclusion: { in: proc { |x| x.status_ids }, ignore_string: :allow_string_param, detect_type: true }, required: false
  validate :validate_ws_id
  validate :validate_ci_ids, if: -> { @request_params.dig(:device42_cmdb_requests_attributes).present? }

  # due by validations
  validates :due_by, date_time: { allow_nil: true }
  validates :due_by, custom_absence: { allow_nil: true, message: :invalid_field }, unless: -> { Account.current.change_sla_policy_enabled? }
  validates :due_by, custom_absence: { allow_nil: true, message: :due_by_on_sla_stop, message_options: { module: :change } }, if: -> { Account.current.change_sla_policy_enabled? && sla_timer_stopped? }
  validate :due_by_gt_created_at, if: -> { due_by && errors[:due_by].blank? }
  validates :skip_lifecycle_validation, data_type: { rules: 'Boolean', allow_nil: true }
  validate :validate_skip_lifecycle_validation, if: -> { skip_lifecycle_validation }

  def initialize(request_params, item, allow_string_param = false)
    # When creating/updating change - All planning fields keys should be skipped in validations.
    self.skip_hash_params_for_parameters = request_params[:skip_hash_params] || []
    super
    @workspace_ids = User.current.user_workspaces(:view_changes).map(&:display_id) | [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
    @request_params = request_params
    @due_by ||= item.try(:due_by).try(:iso8601) if item
  end

  def sla_timer_stopped?
    Account.current.change_status_id_by_sla_timer_from_cache[:off]&.include?(status.to_i)
  end

  def due_by_gt_created_at
    errors.add(:due_by, :due_by_gt_created) if due_by < (@item.try(:created_at) || Time.zone.now)
  end

  def required_based_on_status?
    status.respond_to?(:to_i) && Itil::ChangeConstants::CLOSED == (status.to_i)
  end

  def validate_ws_id
    return unless validation_context.eql?(:update)
    errors.add(:workspace_id, I18n.t('validation.invalid_ws_params', module: "Change")) unless item.workspace_id == workspace_id
  end

  def validate_ci_ids
    ci_params = @request_params[:device42_cmdb_requests_attributes]
    result = Itam::Services::Cmdb::EntitiesValidator.new.validate(ci_params.merge(action: validation_context.to_s), validation_context)
    unless result.valid
      errors.add(:ci_ids, result.errors)
      @request_params.delete(:device42_cmdb_requests_attributes)
      return
    end
    @request_params[:device42_cmdb_requests_attributes] = result.normalized_ids
  end

  def custom_non_dropdown_fields
    return super unless private_ember_update_api?
    super.select { |x| request_params.dig('custom_fields')&.key?(x.name.to_sym) }
  end

  def custom_multi_select_fields
    return super unless private_ember_update_api?
    super.select { |x| request_params.dig('custom_fields')&.key?(x.name.to_sym) }
  end

  def custom_lookup_fields
    return super unless private_ember_update_api?
    super.select { |x| request_params.dig('custom_fields')&.key?(x.name.to_sym) }
  end

  def default_fields_to_validate_private
    @default_fields_to_validate_private ||= default_fields.select { |x| (request_params&.key?(Itil::ApiItilConstants::FIELD_MAPPINGS[x.name.to_sym] || x.name.to_sym) && x.required) || validate_closure_field?(x) }
  end

  def default_fields_to_validate_public
    default_fields.select { |x| x.required || validate_closure_field?(x) }
  end

  def validate_closure_field?(field)
    (field.required_for_closure && required_based_on_status?)
  end

  def default_field_validations
    private_ember_update_api? ? DEFAULT_FIELD_VALIDATIONS_STATUS.slice(*default_fields_to_validate_private.collect { |x| x.name.to_sym }) : DEFAULT_FIELD_VALIDATIONS_STATUS
  end

  def required_default_fields
    private_ember_update_api? ? default_fields_to_validate_private : default_fields_to_validate_public
  end

  def validate_attachment_private?
    private_api?
  end
  alias_method :validate_attachment_size?, :validate_attachment_private?

  def private_ember_update_api?
    @private_ember_update_api ||= ember_source and validation_context.eql?(:update)
  end

  def workspace_id_to_validate
    workspace_id
  end

  def validate_skip_lifecycle_validation
    errors.add(:skip_lifecycle_validation, :invalid_field) if !User.current.is_account_admin? || private_api?
  end

  def module_type
    'change'
  end
end
