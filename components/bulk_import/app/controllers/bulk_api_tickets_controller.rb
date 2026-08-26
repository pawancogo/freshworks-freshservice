# frozen_string_literal: true
# Inheriting TicketsController since calling the parent controller directly won't invoke any callbacks
class BulkApiTicketsController < ::Ticket::TicketsController
  include ::BulkImportConcern
  def run_action(record_data, account_id, user_id, bulk_action_name)
    @bulk_action_name = bulk_action_name
    @entity_type = 'ticket'
    extract_and_remove_attachments(record_data)
    prepare_bulk_action_environment(account_id, user_id, record_data)
    execute_bulk_action
    result = process_result
    handle_attachments(@item, result) if result[:id].present? # Handle attachments only if ticket creation succeeded
    result
  end

  def action_name
    @bulk_action_name
  end

  def cname
    'ticket'
  end

  def get_record_id(response_body)
    record = @item || @ticket
    record&.display_id || response_body.dig(cname, 'id')
  end
end
