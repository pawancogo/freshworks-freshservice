# frozen_string_literal: true
class Problem::ApiValidation < ApiValidation
  include Itil::ItilValidationHelper
  include Itil::AttachmentValidation
  include WorkloadFieldsValidation
  include TimestampFieldsValidationConcern
  include GlobalWorkspaceConcern

  CHECK_PARAMS_SET_FIELDS = %w(requester_id email subject description department
                              custom_fields category sub_category item_category).freeze

  attr_reader :name, :description, :cust_fields, :status_ids, :requester_id, :email, :item,
              :known_error, :custom_fields, :default_fields, :attachments, :category,
              :sub_category, :item_category, :problem_cause, :problem_impact, :problem_symptom, :cloud_attachments

  attr_accessor :group, :department, :agent, :impact, :priority, :description, :category, :sub_category, :item_category,
                :status, :due_by, :subject, :assets, :workspace_id, :workspace_ids, :ember_source, :request_params

  # required default fields based on status
  DEFAULT_FIELD_VALIDATIONS_STATUS =
      {
          status: {custom_inclusion: { in: proc { |x| x.status_ids }, ignore_string: :allow_string_param, detect_type: true }},
          priority: {custom_inclusion: { in: Itil::ProblemConstants::PRIORITY_TOKEN_BY_KEY.keys, ignore_string: :allow_string_param, detect_type: true }},
          impact: {custom_inclusion: { in: Itil::ProblemConstants::IMPACT_TOKEN_BY_KEY.keys, ignore_string: :allow_string_param, detect_type: true }},
          subject: {data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }},
          agent: {custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }},
          group: {custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }},
          department:{custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param, allow_nil: true }},
          description: { data_type: { rules: String } },
          due_by: {data_type: {rules: String, message: :invalid_date_params}},
          category: { data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } },
          sub_category: { data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } },
          item_category: { data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } },
          planned_start_date: {data_type: {rules: String, message: :invalid_date_params}},
          planned_end_date: {data_type: {rules: String, message: :invalid_date_params}},
          planned_effort: {custom_format: { with: ApiConstants::DURATION_REGEX, allow_nil: true, message: :invalid_effort_format }}
      }.freeze

  alias_attribute :group_id, :group
  alias_attribute :department_id, :department
  alias_attribute :owner_id, :agent
  alias_attribute :agent_id, :agent

  validates :email, data_type: { rules: String, allow_nil: true }
  validates :requester_id, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: false, ignore_string: :allow_string_param  }
  validates :email, custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address', allow_nil: false }
  validates :email, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :due_by, data_type: { allow_nil: true, allow_blank: true, rules: String,  message: :invalid_date_params, code: :invalid_date_params }, date_time: { allow_nil: true, allow_blank: true, code: :invalid_date_params, message: :invalid_date_params }
  validates :known_error, {data_type: { rules: 'Boolean', ignore_string: :allow_string_param }}
  validates :assets, data_type: { rules: Array }, allow_nil: true, array: { data_type: { rules: Integer } }
  # default category validations
  validates :category, :sub_category, :item_category, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :problem_cause, :problem_impact, :problem_symptom, data_type: { rules: Hash }, hash: { description: { data_type: { allow_nil: false, rules: String } } }
  validates :custom_fields, data_type: { rules: Hash }
  validates :custom_fields, itil_change_field: { custom_fields:
                                                     {
                                                         validatable_custom_fields: proc { |x| x.custom_non_dropdown_fields },
                                                         required_based_on_status: proc { |x| x.required_based_on_status? },
                                                         required_attribute: :required,
                                                         ignore_string: :allow_string_param
                                                     }
  }
  # validating required default fields
  validates :status, :subject, :priority, :impact, :department, :description, :category, :sub_category, :item_category,
            :group, :agent, :due_by, :planned_start_date, :planned_end_date, :planned_effort, default_field:{
      required_fields: proc { |x| x.required_default_fields },
      field_validations: proc { |x| x.default_field_validations }
      }
  validates :workspace_id, default_field:
    {
      required_fields: proc { |x| x.required_default_fields },
      field_validations: { workspace_id: { custom_inclusion: { in: proc { |x| x.workspace_ids }, ignore_string: :allow_string_param, detect_type: true } } }
    }, if: -> { Account.current.multi_workspace_mode? }

  validate :validate_ws_id
  def required_based_on_status?
    status.to_i == Itil::ProblemConstants::CLOSED
  end

  def default_fields_to_validate
    @default_fields_to_validate ||= default_fields.select { |x| request_params&.key?(Itil::ApiItilConstants::FIELD_MAPPINGS[x.name.to_sym] || x.name.to_sym) }
  end

  def default_field_validations
    private_ember_update_api? ? DEFAULT_FIELD_VALIDATIONS_STATUS.slice(*default_fields_to_validate.collect { |x| x.name.to_sym }) : DEFAULT_FIELD_VALIDATIONS_STATUS
  end

  def required_default_fields
    closure_status = required_based_on_status?
    fields = private_ember_update_api? ? default_fields_to_validate : default_fields
    fields.select { |x| (x.required || (x.required_for_closure && closure_status)) }
  end

  def custom_non_dropdown_fields
    return super unless private_ember_update_api?
    super.select { |x| request_params.dig('custom_fields')&.key?(x.name.to_sym) }
  end

  def private_ember_update_api?
    @private_ember_update_api ||= ember_source and validation_context.eql?(:update)
  end

  def validate_attachment_private?
    private_api?
  end
  alias_method :validate_attachment_size?, :validate_attachment_private?

  def skip_hash_params_for_parameters
    %w[problem_cause problem_impact problem_symptom]
  end

  def initialize(request_params, item, allow_string_param = false)
    super
    @workspace_ids = User.current.user_workspaces(:view_problems).map(&:display_id) | [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
    @request_params = request_params
  end

  def validate_ws_id
    return unless validation_context.eql?(:update)
    errors.add(:workspace_id, I18n.t('validation.invalid_ws_params', module: 'Problem')) unless item.workspace_id == workspace_id
  end

  def workspace_id_to_validate
    workspace_id
  end
end
