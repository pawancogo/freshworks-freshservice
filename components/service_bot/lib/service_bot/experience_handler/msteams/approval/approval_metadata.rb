# frozen_string_literal: true

module ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalMetadata
  include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
  include ServiceBot::ExperienceHandler::Msteams::ApprovalFinder

  def template_params
    {
      approval_id: approval.id,
      subject: approvable.subject,
      human_display_id: approvable.human_display_id,
      view_id: view_id,
      public_url: Account.current.approvals_writes_to_service? ? approval.public_url : approval.public_url(approval.delegatee_id == User.current.id)
    }
  end

  private

  def approvable
    @_approvable ||= approval.approvable
  end
end
