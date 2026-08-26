# frozen_string_literal: true
class RefreshInlineAttachments
  class TransformUrlItilNotes < BaseTransformUrlWorker
    sidekiq_retries_exhausted do |msg, excep|
      refresh_inline_attachment_retry(msg, excep, RefreshInlineAttachments::TransformUrlItilScheduler)
    end

    private

    def process_records
      Account.current.itil_notes.find_in_batches(batch_size: BATCH_SIZE) do |note_bodies|
        note_bodies.each do |note_body|
          note_body_html = note_body.body_html.clone
          next unless note_body_html&.include?(BASE_DOMAIN) || note_body_html&.include?(@old_domain)
          note_body.update(body_html: update_text(note_body_html, @old_domain, @new_domain))
        end
      end
    end

    def next_worker
      RefreshInlineAttachments::TransformUrlItilScheduler
    end
  end
end
