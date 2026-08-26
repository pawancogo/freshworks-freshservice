# frozen_string_literal: true
class RefreshInlineAttachments
  class TransformUrlSolutions < BaseTransformUrlWorker
    sidekiq_retries_exhausted do |msg, excep|
      refresh_inline_attachment_retry(msg, excep, RefreshInlineAttachments::TransformUrlHelpdeskTickets)
    end

    private

    def process_records
      Account.current.solution_articles.where('description LIKE ? OR description LIKE ?', "%#{BASE_DOMAIN}%", "%#{@old_domain}%").each do |art|
        art_html = art.description.clone
        art.update(description: update_text(art_html, @old_domain, @new_domain))
      end
    end

    def next_worker
      RefreshInlineAttachments::TransformUrlHelpdeskTickets
    end
  end
end
