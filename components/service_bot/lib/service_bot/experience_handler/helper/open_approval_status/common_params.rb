# frozen_string_literal: true
module ServiceBot::ExperienceHandler::Helper::OpenApprovalStatus::CommonParams
  include ArchivalConcern
  include ServiceBot::ExperienceHandler::Slack::ApprovalFinder

  ASSETS_PATH = 'https://assets.freshservice.com/service-bot-slack'

  def common_template_params
    {
      approval_type: I18n.t("itil.ticket.approvals.#{Itil::Approval::APPROVAL_TYPES_BY_KEY[approval_type]}"),
      already_approved: already_approved?,
      approved_rejected_msg: approved_rejected_msg,
      approval_group_name: current_approval.try(:group)&.name,
      approval_chain_msg: approval_chain_msg
    }
  end

  def approval_cancelled?
    current_approval.blank? || current_approval.approval_status == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]
  end

  private

  def approval_id
    @params[:approval_id]
  end

  def approval_type
    current_approval.approval_type.presence || Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
  end

  def approval_chain_type
    current_approval.chain.config_type || Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
  end

  def approval_level_status
    @_approval_level_status ||= Account.current.approvals_writes_to_service? ? approval_group_status : ticket.approval_status
  end

  def already_approved_rejected?
    approval_level_status.in?(Itil::Approval::APPROVED_OR_REJECTED)
  end

  def approved_rejected_msg
    return unless already_approved_rejected?
    already_approved? ? I18n.t("answer_bot.templates.already_approved") : I18n.t("answer_bot.templates.already_rejected")
  end

  def approval_chain_msg
    return unless Account.current.parallel_approvals?
    key = "itil.#{approvable_type}.approval_chain"
    chain_approved_or_rejected? ? I18n.t("#{key}.#{chain_status_key}.#{chain_type_key}") : I18n.t("#{key}.#{chain_type_key}")
  end

  def approvable_type
    (@params[:approvable_type] || current_approval.approvable_type).demodulize.downcase
  end

  def chain_type_key
    Itil::Approval::APPROVAL_TYPES_BY_KEY[approval_chain_type]
  end

  def chain_status_key
    Itil::Approval::APPROVAL_STATUS_NAME_BY_KEY[current_approval.chain.status].downcase
  end

  def chain_approved_or_rejected?
    current_approval.chain.status.in?(Itil::Approval::APPROVED_OR_REJECTED)
  end

  def approval_group_peer_responded?
    current_approval.group.status.eql?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded])
  end

  def approval_group_status
    approval_group_peer_responded? ? current_approval.chain.status : current_approval.group.status
  end

  def already_approved?
    approval_level_status.eql?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
  end

  def approval_level_id
    approval ? approval.level_id : ticket.approval_level
  end

  def approvals
    @approvals ||= Account.current.approvals_writes_to_service? ? approvals_from_service : approvals_from_db
  end

  def ticket
    @_ticket ||= @params[:approvable_type].eql?('Itil::Change') ? change_ticket : helpdesk_ticket
  end

  def change_ticket
    Account.current.itil_changes.find_by(display_id: @params[:ticket_display_id])
  end

  def helpdesk_ticket
    Account.current.tickets.find_by(display_id: @params[:ticket_display_id]) || fetch_archived_entity(@params[:ticket_display_id], true)
  end

  def current_approval
    approval.presence || approvals.first
  end

  def remarks(approval:)
    approval.latest_remark.to_s.truncate(500, separator: '').presence || '--'
  end

  def approvals_from_db
    ticket.active_approvals_lt_eq_to_level_id(ticket, approval_level_id)
  end

  def approvals_from_service
    approval_handler = ServiceBot::Approval::ServiceHandler.new(approvable: ticket, options: { level: approval&.level_id, group_id: approval&.approval_set_id})
    approval ? approval_handler.group_specific_approvals : approval_handler.level_specific_approvals
  end
end
