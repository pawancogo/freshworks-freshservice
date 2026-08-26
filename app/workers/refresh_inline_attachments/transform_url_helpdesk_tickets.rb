# frozen_string_literal: true
class RefreshInlineAttachments
  class TransformUrlHelpdeskTickets < BaseTransformUrlWorker
    sidekiq_retries_exhausted do |msg, excep|
      refresh_inline_attachment_retry(msg, excep, RefreshInlineAttachments::TransformUrlCatalogRequestedItemAdditionalValues)
    end

    private

    def process_records
      Account.current.tickets.includes([:ticket_body, :notes]).find_in_batches(batch_size: BATCH_SIZE) do |tickets|
        tickets.each do |ticket|
          ticket_body = ticket.ticket_body
          ticket_body.update(description_html: update_text(ticket_body.description_html, @old_domain, @new_domain)) if ticket_body&.description_html&.include?(BASE_DOMAIN) || ticket_body&.description_html&.include?(@old_domain)
          ticket.notes.each do |note|
            process_notes(note)
          end
        end
      end
    end

    def process_notes(note)
      note_body = note.note_body
      if note_body&.body_html&.include?(BASE_DOMAIN) || note_body&.full_text_html&.include?(BASE_DOMAIN) ||
        note_body&.body_html&.include?(@old_domain) || note_body&.full_text_html&.include?(@old_domain)
        # Update both body_html and full_text_html
        note_body.update(body_html: update_text(note_body.body_html, @old_domain, @new_domain), full_text_html: update_text(note_body.full_text_html, @old_domain, @new_domain))
      end
    end

    def next_worker
      RefreshInlineAttachments::TransformUrlCatalogRequestedItemAdditionalValues
    end
  end
end
