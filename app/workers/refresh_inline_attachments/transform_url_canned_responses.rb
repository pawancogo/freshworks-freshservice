# frozen_string_literal: true
class RefreshInlineAttachments
  class TransformUrlCannedResponses < BaseTransformUrlWorker
    sidekiq_retries_exhausted do |msg, excep|
      refresh_inline_attachment_retry(msg, excep, RefreshInlineAttachments::TransformUrlCatalogItems)
    end

    private

    def process_records
      Account.current.canned_responses.where('content_html LIKE ? OR content_html LIKE ?', "%#{BASE_DOMAIN}%", "%#{@old_domain}%").each do |canned_response|
        canned_response_content_html = canned_response.content_html.clone
        canned_response.update(content_html: update_text(canned_response_content_html, @old_domain, @new_domain))
      end
    end

    def next_worker
      RefreshInlineAttachments::TransformUrlCatalogItems
    end
  end
end
