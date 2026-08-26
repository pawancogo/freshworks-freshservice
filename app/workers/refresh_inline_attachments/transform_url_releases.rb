# frozen_string_literal: true
class RefreshInlineAttachments
  class TransformUrlReleases < BaseTransformUrlWorker
    sidekiq_retries_exhausted do |msg, excep|
      refresh_inline_attachment_retry(msg, excep, RefreshInlineAttachments::TransformUrlSolutions)
    end

    private

    def process_records
      Account.current.releases.includes(:release_body).find_in_batches(batch_size: BATCH_SIZE) do |releases|
        releases.each do |release|
          release_body = release.release_body
          if release_body&.description_html&.include?(BASE_DOMAIN) || release_body&.description_html&.include?(@old_domain)
            release_body_description_html = release_body.description_html.clone
            release_body.update(description_html: update_text(release_body_description_html, @old_domain, @new_domain))
          end
        end
      end
    end

    def next_worker
      RefreshInlineAttachments::TransformUrlSolutions
    end
  end
end
