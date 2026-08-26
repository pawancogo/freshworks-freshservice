# frozen_string_literal: true
class ServiceBot::Channel::ApprovalsController < Public::ApiApprovalsController
  include ServiceBotConcern
  def index
    @response_data = channel_response(payload: approvals_json)
    render '/response', status: :ok
  end

  def show
    @response_data = channel_response(payload: approval_json)
    render '/response', status: :ok
  end

  private

  # JSON
  def approvals_json
    {
      helpdesk_agent: current_user.agent?,
      privilege: {
        private_note: current_user.privilege?(:manage_tickets),
        reply_ticket: current_user.privilege?(:reply_ticket)
      },
      approvals: Itil::ApprovalBlueprint.render_as_hash(approvals, view: :service_bot)
    }
  end
  # JSON
  def approval_json
    Itil::ApprovalBlueprint.render_as_hash(approval, view: :service_bot_approval_show, root: :approval)
  end

  def approval
    @approval ||= if current_account.approvals_writes_to_service?
      approval_from_service_by_id
    else
      scoper.all_approvals(current_user.id).find(params[:id])
    end
  end

  def approval_from_service_by_id
    result = ServiceBot::Approval::ServiceHandler.new(approval_id: params[:id]).approval
    raise ActiveRecord::RecordNotFound unless result
    result
  end

  def scoper
    current_account.approvals
  end

  def approvals
    @approvals ||= if current_account.approvals_writes_to_service?
      approvals_from_service
    else
      paginate_items(scoper.includes(:approvable).itil_approvals(current_user.id).requested_and_peer_responded.newest)
    end
  end

  def approvals_from_service
    ServiceBot::Approval::ServiceHandler.new(options: { page: 1, per_page: 10 }).pending_approvals_with_meta[:approvals]
  end
end
