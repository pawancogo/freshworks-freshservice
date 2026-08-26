# frozen_string_literal: true
module ServiceBot::ExperienceHandler::Slack::ApprovalFinder
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper

  def approval
    @_approval ||= Account.current.approvals_writes_to_service? ? approval_from_service : approval_from_db
  end

  def approval_id
    preserved_context['approval_id']
  end

  def approvable_type
    preserved_context['approvable_type']
  end

  def approval_from_service
    return unless approval_id
    ServiceBot::Approval::ServiceHandler.new(approval_id: approval_id).approval
  end

  def approval_from_db
    ServiceBot::Approval::ServiceHandler.new(approval_id: approval_id).itildesk_approval
  end
end
