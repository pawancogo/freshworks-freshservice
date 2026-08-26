# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::Approval::ValidApproval
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper

  APPROVAL_HANDLER_FORMS = {
    FS_SERVICE_BOT_SLACK_OPEN_APPROVE_MODAL_IN_DM: ServiceBot::ExperienceHandler::Slack::Approval::ApproveModalOpen,
    FS_SERVICE_BOT_SLACK_OPEN_REJECT_MODAL_IN_DM: ServiceBot::ExperienceHandler::Slack::Approval::RejectModalOpen
  }.with_indifferent_access

  def initialize(params:)
    @params = params
  end

  def call
    APPROVAL_HANDLER_FORMS[action_id].new(params: @params).call
  end
end
