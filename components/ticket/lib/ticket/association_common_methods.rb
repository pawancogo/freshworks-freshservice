# frozen_string_literal: true

module Ticket
  module AssociationCommonMethods
    include ArchivalConcern
    private

    def render_associated_response(item_ids)
      load_associated_items(item_ids: item_ids)
      build_index_response
      render_data(@response_data)
    end

    def archival_scoper
      current_account.archived_tickets.permissible(current_user)
    end

    def scoper
      @scoper ||= current_account.tickets.permissible(current_user)
    end

    def load_ticket
      @ticket = scoper.find_by(display_id: params[:ticket_id]) || fetch_archived_entity(params[:ticket_id], true)
      render_errors({ticket_id: I18n.t('validation.ticket_association.permission_ticket')}, {code: :invalid_value}) unless @ticket.present?
    end

    def verify_permission
      render_request_error(:access_denied, 403) unless current_user.has_ticket_permission?(@ticket)
    end
  end
end
