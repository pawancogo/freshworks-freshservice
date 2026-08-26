# frozen_string_literal: true
class ServiceBot::ExperienceHandler::Msteams::ApprovalStatus::OpenApprovalStatusForm
  include ServiceBot::ExperienceHandler::Msteams::TicketFinder
  include ServiceBot::ExperienceHandler::Msteams::ApprovalFinder

  delegate :template_params, :approval_cancelled?, to: :approval_details_helper

  def initialize(params:)
    @params = params
  end

  def call
    open_approval_status_form
  end

  private

  def open_approval_status_form
    return construct_invalid_approval_response if invalid_ticket? || approval_cancelled?
    ServiceBot::Actions::MessagePayloadFactory.new(template_params: template_params, template: :open_approval_status_form).task_fetch_payload
  end

  def approval_details_helper
    @_approval_details_helper ||= ServiceBot::ExperienceHandler::Msteams::ApprovalStatus::OpenApprovalStatusFormHelper.new(params: approval_status_form_params)
  end

  def approval_status_form_params
    { ticket_display_id: ticket_display_id, approval_id: approval_id, approvable_type: approvable_type }
  end

  def construct_invalid_approval_response
    ServiceBot::Actions::MessagePayloadFactory.new(template_params: error_template_params, template: :_error_card).task_fetch_payload
  end

  def invalid_ticket?
    approvable.nil?
  end

  def change_ticket
    Account.current.itil_changes.find_by(display_id: ticket_display_id)
  end

  def error_template_params
    {
      message: error_message,
      width: "small"
    }
  end

  def error_message
    invalid_ticket? ? I18n.t('answer_bot.templates.invalid_ticket') : I18n.t('answer_bot.templates.approval_completed_already', human_display_id: human_display_id, status: 'cancelled')
  end

  def human_display_id
    approvable.human_display_id
  end

  def approvable
    approvable_type&.eql?('Itil::Change') ? change_ticket : ticket
  end
end
