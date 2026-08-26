# frozen_string_literal: true

module Channel
  module Approvals
    class AssociationsController < ApiApplicationController
      include Channel::Common::TcprAssociationConcern
      include Helpdesk::Utils::LocaleMethods
      skip_before_action :load_object, only: %i[tickets itil_changes users post_incident_reports]
      skip_before_action :after_load_object, only: %i[tickets itil_changes users post_incident_reports]
      before_action :load_item_ids, only: %i[tickets itil_changes users post_incident_reports]
      before_action :api_set_locale, only: %i[tickets itil_changes users post_incident_reports], if: :custom_translate?

      SYSTEM_USER_IDENTIFIER = -1

      def itil_changes
        items = Account.current.itil_changes.where(id: @item_ids).includes([:requester, :itil_module_status, :department])
        render_view(Change::ChangeBlueprint, items, :ok, view: :approvals_service_view, root: :itil_changes)
      end

      def post_incident_reports
        items = Account.current.post_incident_reports.where(id: @item_ids)
        render_view(Ticket::PostIncidentReportBlueprint, items, :ok, view: :approvals_service_view, root: :post_incident_reports)
      end

      def users
        @item_ids << Account.current.system_user_from_cache.id if @item_ids.delete(SYSTEM_USER_IDENTIFIER)
        items = Account.current.all_users.where(id: @item_ids)
        render_view(UserBlueprint, items, :ok, view: :approvals_service_view, root: :users)
      end

      private

      def custom_translate?
        params[:custom_translate].eql?('true')
      end

      def ticket_associations
        [:requester, :ticket_status, :itil_ticket, :department]
      end

      def load_tickets
        Account.current.tickets.where(id: @item_ids)
      end

      def view_name
        :approvals_service_view
      end
    end
  end
end
