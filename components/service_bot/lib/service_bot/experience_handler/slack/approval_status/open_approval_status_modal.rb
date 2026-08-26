# frozen_string_literal: true
class ServiceBot::ExperienceHandler::Slack::ApprovalStatus::OpenApprovalStatusModal
  delegate :template_params, :approval_cancelled?, to: :approval_status_modal_helper
  include ServiceBot::ExperienceHandler::Slack::ApprovalFinder
  include ServiceBot::ExperienceHandler::Slack::TicketFinder

  def initialize(params:)
    @params = params
  end

  def call
    valid_approval? ? success_view : failure_view
  end

  private

  def success_view
    {
      "type": 'VIEW_UPDATE',
      "view": SlackBlockKitBuilder.new(template: :open_approval_status_modal, params: template_params).render
    }
  end

  def failure_view
    {
      "type": 'VIEW_UPDATE',
      "view": SlackBlockKitBuilder.new(template: :simple_message_modal, params: error_template_params).render
    }
  end

  def approval_status_modal_helper
    @_approval_status_modal_helper ||= ServiceBot::ExperienceHandler::Slack::ApprovalStatus::OpenApprovalStatusModalHelper.new(params: approval_status_modal_params)
  end

  def approval_status_modal_params
    { ticket_display_id: approvable.display_id, approval_id: approval_id, approvable_type: approvable_type }
  end

  def error_template_params
    {
      title: I18n.t('answer_bot.templates.approval_status_title'),
      message: error_message
    }
  end

  def error_message
    valid_ticket? ? I18n.t('integrations.slack_template.approval_completed_already', human_display_id: human_display_id, status: 'cancelled') : I18n.t('answer_bot.templates.invalid_ticket')
  end

  def valid_approval?
    valid_ticket? && !approval_cancelled?
  end

  def valid_ticket?
    approvable.present?
  end

  def approvable
    approvable_type&.eql?('Itil::Change') ? change_ticket : ticket
  end

  def human_display_id
    approvable.human_display_id
  end
end
