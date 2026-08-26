# frozen_string_literal: true

module Channel
  module Approvals
    class ApprovablePermissionsController < ApiApplicationController
      include Channel::Internal::InternalServicesConcern
      include Ticket::TicketConcern
      include ArchivalConcern

      skip_before_action :after_load_object, only: %i[approvable_permission]

      def approvable_permission
        render_data({approvable: construct_approvable_hash})
      end

      private

      def load_object
        @approvable = if params[:parent].eql?('archived_ticket')
          fetch_archived_entity_by_ticket_id(params[:parent_id], true)
        else
          send("#{params[:parent]}_scoper").find_by(id: params[:parent_id])
        end
      end

      def construct_approvable_hash
        hsh = { id: params[:parent_id], type: ApprovalsService::Constants::APPROVAL_SERVICE_SUPPORTED_MODULES[params[:parent]] }
        if @approvable.present?
          hsh[:object_present] = true
          hsh[:permissible] = permissible_for_approvable?
        else
          hsh.merge!({ object_present: false, permissible: nil })
        end
        hsh
      end

      def permissible_for_approvable?
        case params[:parent]
        when 'change'
          User.current.has_change_permission?(@approvable)
        when 'journey_request_activity'
          User.current.privilege?(:view_journey_requests, @approvable)
        else
          verify_ticket_permission(User.current, @approvable, false)
        end
      end

      def ticket_scoper
        Account.current.tickets.request_type_tickets
      end

      def change_scoper
        Account.current.itil_changes
      end

      def journey_request_activity_scoper
        Account.current.journey_request_activities
      end
    end
  end
end
