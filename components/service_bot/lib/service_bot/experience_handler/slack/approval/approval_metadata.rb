# frozen_string_literal: true

module ServiceBot::ExperienceHandler::Slack::Approval::ApprovalMetadata
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper
  include ServiceBot::ExperienceHandler::Slack::ApprovalFinder
  def template_params
    {
      approval_id: approval.id,
      subject: approvable.subject,
      human_display_id: approvable.human_display_id,
      public_url: Account.current.approvals_writes_to_service? ? approval.public_url : approval.public_url(approval.delegatee_id == User.current.id),
      response_url: @params.dig('action_block', 'payload', 'responseUrl'),
      is_home_tab: preserved_context['is_home_tab']
    }
  end

  private

  def approvable
    @_approvable ||= approval.approvable
  end
end
