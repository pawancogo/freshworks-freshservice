# frozen_string_literal: true
class RefreshInlineAttachments
  class TransformUrlChanges < BaseTransformUrlWorker
    sidekiq_retries_exhausted do |msg, excep|
      refresh_inline_attachment_retry(msg, excep, RefreshInlineAttachments::TransformUrlItilNotes)
    end

    private

    def process_records
      Account.current.itil_changes.includes(:change_body).find_in_batches(batch_size: BATCH_SIZE) do |changes|
        changes.each do |change|
          itil_change_body = change.change_body
          if itil_change_body&.description_html&.include?(BASE_DOMAIN) || itil_change_body&.description_html&.include?(@old_domain)
            itil_change_body_description_html = itil_change_body.description_html.clone
            itil_change_body.update(description_html: update_text(itil_change_body_description_html, @old_domain, @new_domain))
          end
        end
      end
    end

    def next_worker
      RefreshInlineAttachments::TransformUrlItilNotes
    end
  end
end
