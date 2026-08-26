# frozen_string_literal: true

class ServiceBot::Services::SaveApprovalAction
  delegate :errors, to: :@approval

  def initialize(params:, approval:)
    @params = params
    @approval = approval
  end

  def execute
    valid? && update_approval
  end

  private

  def valid?
    case
    when @approval.completed? || get_nth_level_approval_status.in?(Itil::Approval::COMPLETED_APPROVAL_STATUS)
      @approval.errors.add(:base, 'approval_already_completed')
      false
    when invalid_remark?
      @approval.errors.add(:base, 'invalid_remark')
      false
    else
      true
    end
  end

  def update_approval
    status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[action]
    @approval.remark ||= []
    @approval.approval_status = status
    @approval.remark << [status, remark, Time.zone.now.to_i]
    @approval.remark.last << { delegatee_id: @approval.delegatee_id } if User.current.id == @approval.delegatee_id
    @approval.save
  end

  def invalid_remark?
    action.eql?(:rejected) && remark.blank?
  end

  def remark
    @params[:remark]
  end

  def action
    @params[:action]
  end

  def get_nth_level_approval_status
    Itil::Approval::APPROVAL_TOKEN_BY_KEY[@approval.get_nth_level_approval_status(@approval.approvable, @approval.level_id)]
  end
end
