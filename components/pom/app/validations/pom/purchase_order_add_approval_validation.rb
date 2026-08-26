class Pom::PurchaseOrderAddApprovalValidation < ApiValidation
  attr_accessor :approvers_ids, :approval_type
  validates :approval_type, custom_inclusion: {in: [1, 2, 3]}
  validate :validate_approval_settings
  validate :validate_action


  def initialize(params, item)
    @approval_settings = params
    @item = item
    super(params, nil, false)
  end

  def validate_approval_settings
    return unless @approval_settings.present?
    invalid_ids = @approval_settings[:approvers_ids] - Account.current.users.where(id: @approval_settings[:approvers_ids]).pluck(:id)
    errors.add(:approval_settings, "Invalid approver_ids provided : #{invalid_ids}") if invalid_ids.present?
  end

  def validate_action
    errors.add(:base, "Invalid action") unless @item.eligible_next_action?(:add_approval)
  end
end
