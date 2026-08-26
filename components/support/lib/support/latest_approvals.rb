# frozen_string_literal: true

module Support
  class LatestApprovals
    def initialize
      @account = Account.current
      @user = User.current
    end

    def list(size: 4)
      @account.try(:approvals_writes_to_service?) ? list_from_service[0...size] : list_from_db.newest.includes(:approvable).limit(size)
    end

    def count
      @account.try(:approvals_writes_to_service?) ? count_from_service : list_from_db.count
    end

    private

    def request_body
      arguments = {
        user_id: @user.id,
        approvable_types: Itil::Approval::SUPPORT_PORTAL_APPROVABLES
      }
      arguments[:workspace_ids] = Portal.current_or_main.workspace_display_ids if Account.current.multiple_portals_itsm_enabled? && !Portal.current_or_main.all_workspaces_mapped?
      {
        scopes: [
          {
            name: 'portal_pending_approvals',
            arguments: arguments
          }
        ]
      }
    end

    def request_body_for_multiple_approvals
      req_body = request_body
      req_body[:scopes].push({ name: 'newest', arguments: {} })
      req_body
    end

    def list_from_service
      result = ::Approval::ApprovalActionService.call(params: request_body_for_multiple_approvals, action: :filter_multiple_approvals)
      result.success? ? Approval::Record::List.call(response: result.response[:approvals]) : []
    end

    def count_from_service
      result = ::Approval::ApprovalActionService.call(params: request_body, action: :approvals_count_by_scope)
      result.success? ? result.response[:count] : 0
    end

    def list_from_db
      Itil::Approval.from_portal_workspaces.portal_pending_approvals(@user.id)
    end
  end
end
