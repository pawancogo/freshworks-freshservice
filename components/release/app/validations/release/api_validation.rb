#frozen_string_literal: true
class Release::ApiValidation < ApiValidation
  include Itil::ItilValidationHelper
  include WorkloadFieldsValidation
  include Itil::AttachmentValidation
  include GlobalWorkspaceConcern

  CHECK_PARAMS_SET_FIELDS = %w(subject description department custom_fields category sub_category item_category).freeze

  attr_accessor :name, :description, :subject, :department, :cust_fields, :agent, :agent_id, :status, :status_ids, :priority,
                :release_type, :group, :item, :owner_id, :test_plan_attachments,
                :build_plan_attachments, :custom_fields, :default_fields, :attachments, :category, :sub_category, :item_category,
                :work_start_date, :work_end_date, :associated_change_ids, :assets, :workspace_id, :workspace_ids, :cloud_attachments

  # required default fields based on status
  DEFAULT_FIELD_VALIDATIONS_STATUS =
  {
    status: {custom_inclusion: { in: proc { |x| x.status_ids }, ignore_string: :allow_string_param, detect_type: true }},
    priority: {custom_inclusion: { in: Itil::ReleaseConstants::PRIORITY_TOKEN_BY_KEY.keys, ignore_string: :allow_string_param, detect_type: true }},
    release_type: {custom_inclusion: { in: Itil::ReleaseConstants::TYPE_TOKEN_BY_KEY.keys, ignore_string: :allow_string_param, detect_type: true }},
    subject: {data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }},
    agent: {custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }},
    group: {custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }},
    department:{custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param, allow_nil: true }},
    planned_start_date: {data_type: {rules: String, message: :invalid_date_params}},
    planned_end_date: {data_type: {rules: String, message: :invalid_date_params}}
  }.freeze

  alias_attribute :type, :release_type
  alias_attribute :group_id, :group
  alias_attribute :department_id, :department
  alias_attribute :owner_id, :agent
  alias_attribute :agent_id, :agent

  validates :test_plan_attachments, :build_plan_attachments,
    data_type: { rules: Array, allow_nil: true }, array: { data_type: { rules: ApiConstants::UPLOADED_FILE_TYPE, allow_nil: true } }

  # validation for associations in array type
  validates :associated_change_ids, data_type: {rules: Array, allow_nil: true}, array:{custom_numericality:{only_integer: true, greater_than: 0}}

  # default category validations
  validates :category, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :sub_category, data_type: { rules: String, allow_nil: true  }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :item_category, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :custom_fields, data_type: { rules: Hash }
  validate :validate_work_date
  validates :assets, data_type: { rules: Array }, allow_nil: true, array: { data_type: { rules: Integer } }
  validates :custom_fields, itil_change_field: { custom_fields:
                                                 {
                                                   validatable_custom_fields: proc { |x| x.custom_non_dropdown_fields },
                                                   required_based_on_status: proc { |x| x.required_based_on_status? },
                                                   required_attribute: :required,
                                                   ignore_string: :allow_string_param
                                                 }
                                                 }
  # validating required default fields
  validates :release_type, :status, :subject, :priority, :department,
  :group, :agent, :planned_end_date, :planned_start_date, default_field:{
    required_fields: proc { |x| x.required_default_fields },
    field_validations: DEFAULT_FIELD_VALIDATIONS_STATUS
  }

  validates :workspace_id, default_field:
    {
      required_fields: proc { |x| x.required_default_fields },
      field_validations: { workspace_id: { custom_inclusion: { in: proc { |x| x.workspace_ids }, ignore_string: :allow_string_param, detect_type: true } } }
    }, if: -> { Account.current.multi_workspace_mode? }
  validate :validate_ws_id

  def initialize(request_params, item, allow_string_param = false)
    super
    @workspace_ids = User.current.user_workspaces(:view_releases).map(&:display_id) | [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
  end

  def required_based_on_status?
    status.respond_to?(:to_i) && Itil::ReleaseConstants::COMPLETED == status.to_i
  end

  def validate_work_date
    return if Itil::ReleaseConstants::COMPLETED != status.to_i || (work_start_date.blank? && work_end_date.blank?)
    if (work_start_date.blank? & work_end_date.present? | work_start_date.present? &
        work_end_date.blank?)
      errors.add(:work_date, :work_start_end_date)
      return false
    end
    begin
      DateTime.iso8601(work_start_date) if work_start_date
      DateTime.iso8601(work_end_date) if work_end_date
    rescue Exception => e
      errors.add(:invalid_date, :invalid_date_params)
      return false
    end
    start_time_val = Time.parse(work_start_date) + 859.seconds
    end_time_cal =  (work_end_date > start_time_val.iso8601)
    if end_time_cal.eql?(false)
      errors.add(:greater_than, :work_end_time_greater)
    else
      true
    end
  end

  def validate_ws_id
    return unless validation_context.eql?(:update)
    errors.add(:workspace_id, I18n.t('validation.invalid_ws_params', module: "Release")) unless item.workspace_id == workspace_id
  end

  def validate_attachment_size?
    private_api?
  end

  def workspace_id_to_validate
    workspace_id
  end
end
