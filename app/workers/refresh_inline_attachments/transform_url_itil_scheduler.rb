# frozen_string_literal: true
class RefreshInlineAttachments
  class TransformUrlItilScheduler < BaseTransformUrlWorker
    sidekiq_retries_exhausted do |msg, excep|
      refresh_inline_attachment_retry(msg, excep, RefreshInlineAttachments::TransformUrlPosts)
    end

    private

    def process_records
      Account.current.schedules.includes(:handler).find_in_batches(batch_size: BATCH_SIZE) do |schedules|
        schedules.each do |schedule|
          handler_body = schedule.handler
          if handler_body&.description_html&.include?(BASE_DOMAIN) || handler_body&.description_html&.include?(@old_domain)
            handler_body_description_html = handler_body.description_html.clone
            handler_body.update(description_html: update_text(handler_body_description_html, @old_domain, @new_domain))
          end
        end
      end
    end

    def next_worker
      RefreshInlineAttachments::TransformUrlPosts
    end
  end
end
