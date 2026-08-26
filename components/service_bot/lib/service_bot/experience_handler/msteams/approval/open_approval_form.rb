# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Msteams::Approval::OpenApprovalForm
  include ServiceBot::ExperienceHandler::Msteams::ApprovalFinder
  def initialize(params:)
    @params = params
  end

  def call
    open_approval_form
  end

  private

  def open_approval_form
    return send_approval_not_found_response unless approval
    return approval_not_allowed_response if Account.current.ticket_archival? && approval.approvable_type.eql?(TicketConstants::ARCHIVED_TICKET_MODEL)
    valid_approval? ? valid_approval_response : invalid_approval_response
  end

  def valid_approval_response
    ServiceBot::ExperienceHandler::Msteams::Approval::ValidApproval.new(params: @params).call
  end

  def invalid_approval_response
    ServiceBot::ExperienceHandler::Msteams::Approval::InvalidApproval.new(params: @params, approval_status: approval_status).call
  end

  def send_approval_not_found_response
    ServiceBot::ExperienceHandler::Msteams::Approval::UnavailableApproval.new(params: @params).call
  end

  def approval_not_allowed_response
    ServiceBot::Actions::MessagePayloadFactory.new(
      template: :_error_card,
      template_params: {
        message: I18n.t('answer_bot.cant_perform_action_on_archived_ticket')
      }
    ).task_fetch_payload
  end

  def valid_approval?
    !approval_status.in?(Itil::Approval::APPROVED_OR_REJECTED_OR_CANCELLED)
  end

  def ticket_approval_status
    approval.get_nth_level_approval_status(approval.approvable, approval.level_id)
  end

  def approval_status
    @_approval_status ||= approval_peer_responded? ? approval_level_status : approval.approval_status
  end

  def approval_group_status
    approval_group_peer_responded? ? approval.chain.status : approval.group.status
  end

  def approval_peer_responded?
    approval.approval_status.eql?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded])
  end

  def approval_group_peer_responded?
    approval.group.status.eql?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded])
  end

  def approval_level_status
    Account.current.approvals_writes_to_service? ? approval_group_status : ticket_approval_status
  end
end
