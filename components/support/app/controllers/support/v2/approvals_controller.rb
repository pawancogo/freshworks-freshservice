# frozen_string_literal: true
class Support::V2::ApprovalsController < Support::V2::BaseController
  def pending
    if Account.current.approvals_writes_to_service?
      approvals_resp = new_approvals_response
      approvals_resp.success? ? render_response(payload: approvals_resp.response) : render_response(status: :internal_server_error)
    else
      render_response(payload: approvals_json)
    end
  end

  private

  def approvals_json
    # request host is being passed to form approval url in same domain instead of redirecting to different portal domain for maintaining user experience
    all_approvals = safe_send("#{current_filter}_approvals")
    preload_associations(all_approvals) if is_native_mobile?
    Itil::ApprovalBlueprint.render_as_json(all_approvals, view: :support, meta: page_meta(safe_send("#{current_filter}_approvals")), root: :approvals, qualify_for_day_pass: qualify_for_day_pass?, mobile_request: is_native_mobile?, host: request.host)
  end

  # def pending_approvals, def historic_approvals are defined
  %w(pending historic).each do |view_name|
    define_method "#{view_name}_approvals" do
      @_approvals ||= Itil::Approval.includes(:approvable, user: :avatar).from_portal_workspaces.safe_send("portal_#{view_name}_approvals", current_user.id).newest.paginate(page_params)
    end
  end

  def preload_associations(all_approvals)
    approvals_by_type = all_approvals.index_by(&:approvable_type)
    Itil::Approval::PRELOAD_APPROVAL_ASSOCIATIONS_BY_MODULE.each do |module_name, associations|
      records = approvals_by_type[module_name]
      ActiveRecord::Associations::Preloader.new(records: Array(records), associations: { approvable: associations | [:requester] }).call if records.present?
    end
  end

  def current_filter
    params[:approval_filter].in?(Itil::Approval::SUPPORT_PORTAL_APPROVAL_VIEWS) ? params[:approval_filter] : Itil::Approval::DEFAULT_APPROVAL_VIEW
  end

  def new_approvals_response
    ::Approval::ApprovalActionService.call(
      parent_obj: nil,
      params: service_params,
      options: { view: :support_v2_index, mobile_request: is_native_mobile?, qualify_for_day_pass: qualify_for_day_pass?, host: request.host },
      action: :support_list_approvals
    )
  end

  def service_params
    payload = {
      current_filter: current_filter,
      paginate_params: page_params,
      approvable_type: Itil::Approval::SUPPORT_PORTAL_APPROVABLES
    }
    return payload if !Account.current.multiple_portals_itsm_enabled? || Portal.current_or_main.all_workspaces_mapped?
    payload[:workspace_ids] = Portal.current_or_main.workspace_display_ids.presence || [-1]
    payload
  end
end
