# frozen_string_literal: true
class Itil::ApprovalValidation < ApiValidation
  attr_accessor :email_content, :notified_to, :approval_type, :action, :approval_view, :approval_filter, :order_by, :order_type, :approval_status, :status, :parent, :cab_id, :group_id, :requester_group_id, :approval_group_id
  # Not supporting to cancel solution article approval. if in future other modules required to cancel approval and going to modify below validation
  # then make sure that handle solution article case also.
  def initialize(params)
    super
    # for change module email_content param is not mandatory
    @email_content_required = !params[:module_name].eql?('change')
    @approval_status = params[:approval_status]['id'] if !private_api? && params[:approval_status]
  end

  validates :email_content, required: @email_content_required, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_TEXT, minimum: 1, message: :too_long_too_short }, if: -> { private_api? && @action.to_sym.eql?(:create) }
  validates :notified_to, required: true, data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, if: -> { @action.to_sym.eql?(:create) }
  validates :approval_type, required: true, custom_inclusion: { in: Itil::Approval::APPROVAL_TYPES_BY_KEY.keys[0..3] }, if: -> { @action.to_sym.eql?(:create) }
  validates :approval_view, custom_inclusion: { in: Itil::Approval::SUPPORT_PORTAL_APPROVAL_VIEWS }
  validates :approval_filter, custom_inclusion: { in: Itil::Approval::APPROVAL_FILTER_BY_KEY.keys }
  validates :order_type, custom_inclusion: { in: Itil::Approval::APPROVAL_SORT_ORDER }
  validates :order_by, custom_inclusion: { in: Itil::Approval::APPROVAL_SORT_BY_FIELDS }
  validates :approval_status, data_type: { rules: Integer }, required: true, custom_inclusion: { in: [Itil::Approval::APPROVAL_TOKEN_BY_KEY.keys[3]], message: :approval_status_not_allowed }, if: -> { !private_api? && @action.to_sym.eql?(:update) }
  validates :status, data_type: { rules: String }, custom_inclusion: { in: Itil::ApiApprovalsConstants::PUBLIC_FILTER_APPROVAL_STATUS }, if: -> { @action.to_sym.eql?(:filter_approval) }
  validates :parent, required: true, data_type: { rules: String }, custom_inclusion: { in: Itil::ApiApprovalsConstants::MODULE_TO_CLASS_MAPPING.keys }, if: -> { @action.to_sym.eql?(:filter_approval) }
  validates :cab_id, required: true, if: -> { @action.to_sym.eql?(:cab_members) }
  validates :group_id, required: true, if: -> { @action.to_sym.eql?(:group_members) }
  validates :requester_group_id, required: true, if: -> { @action.to_sym.eql?(:requester_group_members) }
  validates :approval_group_id, data_type: { rules: Integer }, if: -> { !private_api? }
end
