# frozen_string_literal: true
module ServiceBot::ExperienceHandler::Msteams::ApprovalFinder
  include ServiceBot::ExperienceHandler::Msteams::PayloadHelper

  def approval
    @_approval ||= Account.current.approvals_writes_to_service? ? approval_from_service : approval_from_db
  end

  def approval_id
    payload[:approval_id]
  end

  def approvable_type
    payload[:approvable_type]
  end

  def approval_from_db
    ServiceBot::Approval::ServiceHandler.new(approval_id: approval_id).itildesk_approval
  end

  def approval_from_service
    return unless approval_id
    ServiceBot::Approval::ServiceHandler.new(approval_id: approval_id).approval
  end
end
