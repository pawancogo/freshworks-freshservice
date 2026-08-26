# frozen_string_literal: true

module Ticket
  class PirApprovalChainsController < ::Itil::ApiApprovalChainsController
    include Ticket::TicketConcern
    include Ticket::PirApprovalControllerConcern

    before_action :check_privilege, only: [:update, :cancel]
    before_action :validate_filter_params, only: [:index]

    def cancel
      @item.transaction do
        @item.update!(approval_status: :cancelled)
      end

      begin
        canceled_chain_response = ::ApprovalChain::Service.call(
          params: params,
          parent_obj: @item,
          options: { client_type: client_type, view: :private_index },
          action: :cancel_approval_groups
        )
        render_data(canceled_chain_response.response, status: canceled_chain_response.code)
      rescue => e
        Rails.logger.error("Cancel approval chain failed: #{e.message}")
        render_data({ message: 'Approval chain cancelled locally but sync failed' }, status: 200)
      end
    end

    def check_privilege
      current_user.privilege?(:manage_post_incident_report)
    end

    def validate_params
      return if action_name.to_sym == :cancel
      super
    end

    private

    def validate_filter_params
      super(%w(ticket_id post_incident_report_id))
    end
  end
end
