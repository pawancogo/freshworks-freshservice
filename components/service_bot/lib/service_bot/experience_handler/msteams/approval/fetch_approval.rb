# frozen_string_literal: true
class ServiceBot::ExperienceHandler::Msteams::Approval::FetchApproval
  def initialize(params:)
    @params = params
  end

  def call
    valid_approval? ? post_approval_info_to_channel : post_invalid_access_error
  end

  private

  def post_approval_info_to_channel
    ServiceBot::Msteams::Notifications::ApprovalNotification.new(params: approval_params).call
  end

  def post_invalid_access_error
    ServiceBot::Actions::PostMessage.new(payload: invalid_access_payload).call
  end

  def invalid_access_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: dm_context,
      template: :text_message,
      template_params: { message: error_message }
    ).teams_dm_payload
  end

  def dm_context
    { user_email: user_email, channel_type: 'ms_teams' }
  end

  def valid_approval?
    approval.present? && !archived_approval?
  end

  def archived_approval?
    approval.try(:approvable_type).eql?(TicketConstants::ARCHIVED_TICKET_MODEL)
  end

  def approval
    @_approval ||= Account.current.approvals_writes_to_service? ? approval_from_service : approval_from_db
  end

  def approval_from_service
    return unless approval_id
    ServiceBot::Approval::ServiceHandler.new(approval_id: approval_id).approval
  end

  def approval_from_db
    ServiceBot::Approval::ServiceHandler.new(approval_id: approval_id).itildesk_approval
  end

  def approval_id
    @params.dig(:action_block, :payload, :value)[:approval_id]
  end

  def approval_params
    {
      approval: approval,
      approver: User.current,
      hide_title: true,
      user_email: user_email
    }
  end

  def user_email
    @params.dig(:appUser, :profile, :profileUniqueId)
  end

  def error_message
    archived_approval? ? I18n.t("answer_bot.cant_perform_action_on_archived_ticket") : I18n.t("answer_bot.approval_unavailable")
  end
end
