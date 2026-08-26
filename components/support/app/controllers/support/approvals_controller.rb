class Support::ApprovalsController < SupportController
  before_action :require_user, only: :pending
  include Support::ApprovalsHelper

  def pending
    @approvals = Account.current.approvals_writes_to_service? ? approvals_list : safe_send("#{current_filter}_approvals").newest.paginate(page: params[:page], per_page: 10)
    @host = request.host
    @protocol = request.protocol
    @is_oa_without_day_pass = qualify_for_day_pass? && !current_user.check_pass_granted_or_available
    respond_to do |format|
      format.js do
        render 'approval_filter', formats: [:rjs]
      end
      format.html { set_portal_page :pending_approvals }
    end
  end

  private

  # def pending_approvals, def historic_approvals are defined
  %w(pending historic).each do |view_name|
    define_method "#{view_name}_approvals" do
      Itil::Approval.includes(:approvable).from_portal_workspaces.safe_send("portal_#{view_name}_approvals", current_user.id)
    end
  end

  def approvals_list
    approvals_resp = approvals_from_microservice
    results = (approvals_resp.success? ? Approval::Record::List.call(response: approvals_resp.response[:approvals]) : []).paginate(page: 1, per_page: 10)
    WillPaginate::PaginationHandler.call(total_entries: approvals_resp.response.dig(:meta, :total_entries),
                                         current_page: params[:page],
                                         paginated_results: results) if approvals_resp.success? && approvals_resp.response[:meta]
    results
  end

  def approvals_from_microservice
    ::Approval::ApprovalActionService.call(params: service_params, parent_obj: nil, action: :support_list_approvals)
  end

  def service_params
    payload = {
      current_filter: current_filter,
      paginate_params: {
        page: (params[:page] || 1).to_i,
        per_page: 10
      },
      approvable_type: Itil::Approval::SUPPORT_PORTAL_APPROVABLES
    }
    return payload if !Account.current.multiple_portals_itsm_enabled? || Portal.current_or_main.all_workspaces_mapped?
    payload[:workspace_ids] = Portal.current_or_main.workspace_display_ids.presence || [-1]
    payload
  end

  def current_filter
    @current_filter = cookies[:approval_filter]
    return @current_filter.to_sym if params[:approval_filter].nil? && Itil::Approval::SUPPORT_PORTAL_APPROVAL_VIEWS.include?(@current_filter)
    @current_filter = Itil::Approval::SUPPORT_PORTAL_APPROVAL_VIEWS.include?(params[:approval_filter]) ? set_cookie(:approval_filter, Itil::Approval::DEFAULT_APPROVAL_VIEW) : Itil::Approval::DEFAULT_APPROVAL_VIEW.to_sym
  end
end
