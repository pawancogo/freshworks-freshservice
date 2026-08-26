# frozen_string_literal: true
module Ticket
  class PirApprovalsController < Itil::ApiApprovalsController
    include Ticket::TicketConcern
    include Ticket::PirApprovalControllerConcern

    before_action :load_parent, only: [:update, :resend, :cancel]
    before_action :check_review_privilege, only: [:update]
    before_action :check_privilege, except: [:update]
    before_action :check_cancellation_privilege, only: [:cancel]

    def load_parent
      @item = fetch_parent_object
      log_and_render_404 and return unless @item
      render_request_error :access_denied, 403 and return unless can_access_parent?
    end

    def resend
      new_resend_response
    end

    def cancel_permission?
      check_privilege
    end

    def new_resend_response
      view_type = :private_show if private_api?
      result = ::Approval::ApprovalActionService.call(params: params, parent_obj: @item,
                                                      options: {client_type: client_type, view: view_type},
                                                      action: :send_reminder)
      head :ok and return unless private_api?
      # to removed once common Private Approval Index transformer issue is resolved
      result.response[:approval][:post_incident_report_id] = result.response[:approval].delete('postincidentreport_id')
      render_data(result.response, status: result.code)
    end

    def check_privilege
      current_user.privilege?(:manage_post_incident_report)
    end

    def check_cancellation_privilege
      render_request_error :access_denied, 403 and return unless cancel_permission?
    end

    def check_review_privilege
      return if current_user.privilege?(:review_post_incident_report)
      render_request_error :access_denied, 403 and return
    end

    def private_view_type
      # As PIR follows V2 flow override to use private_index_v2 view
      :private_index_v2
    end
  end
end
