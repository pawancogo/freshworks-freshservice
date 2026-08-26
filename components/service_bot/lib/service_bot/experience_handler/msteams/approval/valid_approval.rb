# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Msteams::Approval::ValidApproval
  include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
  APPROVAL_HANDLER_FORMS = {
    approval_approve: ServiceBot::ExperienceHandler::Msteams::Approval::ApproveForm,
    approval_reject: ServiceBot::ExperienceHandler::Msteams::Approval::RejectForm
  }.with_indifferent_access

  def initialize(params:)
    @params = params
  end

  def call
    APPROVAL_HANDLER_FORMS[action_id].new(params: @params).call
  end

  private

  def action_id
    payload[:approval_action]
  end
end
