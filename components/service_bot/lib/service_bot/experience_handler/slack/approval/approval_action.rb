# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::Approval::ApprovalAction
  include ServiceBot::ExperienceHandler::Slack::ApprovalFinder
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper

  APPROVAL_ACTION =
    {
      FS_SERVICE_BOT_SLACK_APPROVAL_APPROVE_IN_DM: :approved,
      FS_SERVICE_BOT_SLACK_APPROVAL_REJECT_IN_DM: :rejected
    }.with_indifferent_access

  def initialize(params:)
    @params = params
  end

  def call
    save_approval_action ? success_response : failure_response
  end

  private

  def save_approval_action
    Account.current.approvals_writes_to_service? ? save_approval_in_service : save_approval_in_db
  end

  def save_approval_in_db
    ServiceBot::Services::SaveApprovalAction.new(params: { remark: remark, action: action }, approval: approval).execute
  end

  def success_response
    ServiceBot::ExperienceHandler::Slack::Approval::Action::Success.new(params: @params).call
  end

  def failure_response
    case approval_error_message
    when 'approval_already_completed'
      ServiceBot::ExperienceHandler::Slack::Approval::Action::AlreadyCompleted.new(params: @params).call
    else
      ServiceBot::ExperienceHandler::Slack::Approval::Action::NotSaved.new(params: @params).call
    end
  end

  def remark
    textbox_value('approval_remark')
  end

  def action
    APPROVAL_ACTION[action_id]
  end

  def save_approval_in_service
    @approval_resp = ::Approval::ApprovalActionService.call(
        params: {
          id: approval_id,
          approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[action],
          remark: remark,
        },
        options: { client_type: :private, view: :private_index },
        action: :update_approval
      )
    @approval_resp.success?
  end

  def approval_error_message
    Account.current.approvals_writes_to_service? ? @approval_resp.response.dig(:errors, 0, :message) : approval.errors.messages[:base][0]
  end
end
