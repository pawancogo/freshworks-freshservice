class Public::ApiApprovalsController < ApiApplicationController

  before_action :load_approval, :privilege_for_approval?, only: [:update], unless: :feature_enabled?
  skip_before_action :check_privilege
  skip_before_action :load_object, if: :feature_enabled?

  def update
    Account.current.approvals_writes_to_service? ? new_update_response : old_update_response
  end

  private

  def render_approvals
    approvable = @item.approvable
    approvals = approvable.approvals.includes(:approvable, :delegatee, user: [:avatar], member: [:avatar]).nth_level(@item.level_id)
    render_view(Itil::ApprovalBlueprint, approvals, 200, {view: :private_index, root: :approvals, meta: {approval_status: approvable.try(:approval_status)}})
  end

  def privilege_for_approval?
    render_response("Unauthorized Access") and return unless @current_user and [@item.delegatee_id, @item.member_id].include? @current_user.id
  end

  def set_approval_status_and_remark(item, is_delegatee, approval_status, remark)
    item.remark ||= []
    item.approval_status = approval_status
    item.remark << [approval_status.to_i, "#{RailsFullSanitizer.sanitize(remark)}", Time.zone.now.to_i]
    item.remark.last << {delegatee_id: item.delegatee_id} if @current_user.id.eql?(is_delegatee)
    item.last_reminded_at = nil
  end

  def load_approval
    approval_id = @item.id_with_fallback
    @item, @is_delegatee = load_approval_from_payload(@item)
    approval_status = Itil::Approval::APPROVAL_TOKEN_BY_KEY[current_account.approvals.by_service_id_or_id(id: approval_id).first.approval_status]
    render_response(approval_status) and return if approval_status.in? Itil::Approval::COMPLETED_APPROVAL_STATUS
    render_response("pending_approval") and return unless @item
  end

  def load_approval_from_payload(item)
    approval_id = item.id_with_fallback
    is_delegatee = item.delegatee_id
    item = current_account.approvals.requested_and_peer_responded.by_service_id_or_id(id: approval_id).first
    item = item.approvable.latest_approvals.by_service_id_or_id(id: approval_id).first ? item : nil if item
    return item, is_delegatee
  end

  def render_response(reason)
    @json_response = { reason: reason }.to_json
    render "/json_response"
  end

  def scoper
    current_account.approvals
  end

  def load_object
    @item = scoper.by_service_id_or_id(id: params[:id]).first
    log_and_render_404 unless @item
  end

  def feature_enabled?
    Account.current.approvals_writes_to_service?
  end

  def old_update_response
    set_approval_status_and_remark(@item, @is_delegatee, params[:approval_status], params[:remark])
    render_custom_errors(@item) and return unless @item.save
    private_api? ? render_approvals : render_response('success')
  end

  def new_update_response
    result = ::Approval::ApprovalActionService.call(params: params, parent_obj: @item, options: { client_type: :private, view: view_type }, action: :update_approval)
    render_data(result.response, status: result.code)
  end

  def view_type
    Account.current.parallel_approvals? ? :private_index_v2 : :private_index
  end
end
