# frozen_string_literal: true

# Inheriting ConversationsController since calling the parent controller directly won't invoke any callbacks
class BulkApiNotesController < ::Ticket::ConversationsController
  include ::BulkImportConcern

  NOTE_CREATION_FAILED = 'note_creation_failed'.freeze
  def run_action(payload_json, account_id, user_id, bulk_action_name)
    @bulk_action_name = bulk_action_name
    @entity_type = 'note'
    payload = setup_context_and_validate(payload_json, user_id)
    return ticket_not_found_error unless @ticket

    prepare_note_request(payload)
    execute_and_handle_response(account_id)
  end

  def construct_params(record_data)
    {
      'body' => record_data[:body],
      'private' => record_data[:private] || false,
      'user_id' => record_data[:user_id],
      'incoming' => record_data[:incoming] || false
    }
  end

  def cname
    'conversation'
  end

  def action_name
    @bulk_action_name
  end

  def params_hash(param)
    return param.to_h.with_indifferent_access if param.respond_to?(:to_h)
    param
  end

  def build_object
    @item = scoper.new(params_hash(params[cname]))
    @item.notable = @ticket
  end

  private

  def setup_context_and_validate(payload_json, user_id)
    payload = payload_json.symbolize_keys!
    @ticket_id = payload[:ticket_id]
    @current_account ||= ::Account.current
    @current_user ||= (::User.current = @current_account.technicians.find_by(id: user_id))

    # Ensure workspace context similar to tickets flow
    set_current_context(payload[:workspace_id] || payload['workspace_id'])

    @ticket = @current_account.tickets.find_by(display_id: @ticket_id)
    payload
  end

  def prepare_note_request(payload)
    extract_and_remove_attachments(payload)
    initialize_request_and_response("/api/v2/tickets/#{@ticket_id}/notes")
    ticket_note = construct_params(payload)
    initialize_params(ticket_note, { id: @ticket_id })
  end

  def execute_and_handle_response(account_id)
    build_object
    run_callbacks(:process_action) { create }

    ::Rails.logger.info("BulkApiNotes API Response: status=#{response.status}, body=#{response.body}, ticket_id=#{@ticket_id}")
    response_body = parse_json(response.body)
    result = build_result(response_body, @item, response.status)

    # Handle attachments only if note creation succeeded
    handle_attachments(@item, result) if result[:id].present?

    result
  end

  def build_result(response_body, record, status)
    result = {
      id: response_body&.dig(cname, 'id') || record&.id
    }

    return result if status.to_s.match?(/^2\d{2}$/)

    if response_body.present? && response_body['errors'].present?
      result[:errors] = [
        {
          code: self.class::NOTE_CREATION_FAILED,
          errors: response_body['errors']
        }
      ]
    elsif response_body.present? && response_body['message'].present?
      raise ::ArgumentError, response_body['message']
    end

    result
  end

  def ticket_not_found_error
    ::Rails.logger.error("Ticket not found: ticket_id=#{@ticket_id}, account_id=#{@current_account&.id}")
    raise ::ArgumentError, 'Invalid ticket id'
  end
end
