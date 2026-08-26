# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalAction
  include ServiceBot::ExperienceHandler::Msteams::ApprovalFinder
  include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
  include ServiceBot::Helpers::AccountDomainHelper
  include ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalActionResponseHelper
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

  def success_response
    update_approval_details_card(metadata: success_response_metadata)
  end

  def failure_response
    case approval_error_message
    when 'invalid_remark'
      construct_invalid_remark_response
    when 'approval_already_completed'
      construct_completed_approval_response
    else
      construct_action_not_saved_response
    end
  end

  def remark
    payload[:"#{action}_remark"]
  end

  def action
    APPROVAL_ACTIONS[payload[:action_id]][:action]
  end

  def save_approval_in_db
    ServiceBot::Services::SaveApprovalAction.new(params: { remark: remark, action: action }, approval: approval).execute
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
