# frozen_string_literal: true
module Offboarding
  module RequestActionHelper
    def update_eof_request_status(eof_req, status_id)
      ticket_id, failed_id, error_set = nil, nil, []
      Offboarding::RequestDelegator.new({offboarding_req: eof_req, action: action}).valid?
      if eof_req.errors.blank?
        ticket_id = eof_req.ticket_id if eof_req.ticket_id
        eof_req.update(status: status_id)
      else
        failed_id = eof_req.id
        error_set = eof_req.errors.map { |error| {id: eof_req.display_id, code: error.attribute, message: error.message} }
      end
      [ticket_id, failed_id, error_set]
    end

    def transform_error_message(error_set)
      error_set = error_set.group_by { |item| item[:code] }.map do |code, items|
        ids = items.map { |item| item[:id] }
        { ids: ids, code: code, message: items.first[:message] }
      end
      {errors: error_set}
    end

    def render_bulk_action_response(args)
      if args[:failed_ids].size.zero?
        head :no_content
      else
        @response_data = {
            success: 'partial',
            total_count: params[:ids].size,
            success_count: params[:ids].size - args[:failed_ids].size,
            failed_count: args[:failed_ids].size
        }
        @response_data.merge!(transform_error_message(args[:error_set]))
        render_data(@response_data, status: :multi_status)
      end
    end

    def enqueue_ticket_close_worker(ticket_ids)
      SidekiqWorker.enqueue(Ticket::MarkAsClosedWorker, ticket_ids: ticket_ids, status_id: ::Ticket::TicketField::TicketStatus::CLOSED, action: action, disable_notification: false, skip_eob_eof_status_update: true)
    end

    def enqueue_ticket_delete_worker(ticket_ids)
      SidekiqWorker.enqueue(Ticket::MarkAsDeletedWorker, ticket_ids: ticket_ids, deleted: true, action: action, disable_notification: false, skip_eob_eof_status_update: true) if ticket_ids.present?
    end
  end
end
