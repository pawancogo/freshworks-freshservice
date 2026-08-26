# frozen_string_literal: true
class RefreshInlineAttachments
  class TransformUrlPosts < BaseTransformUrlWorker
    sidekiq_retries_exhausted do |msg, excep|
      refresh_inline_attachment_retry(msg, excep, RefreshInlineAttachments::TransformUrlProblems)
    end

    private

    def process_records
      Account.current.posts.where('body_html like ? OR body_html LIKE ?', "%#{BASE_DOMAIN}%", "%#{@old_domain}%").each do |post|
        body_html = post.body_html.clone
        post.update(body_html: update_text(body_html, @old_domain, @new_domain))
      end
    end

    def next_worker
      RefreshInlineAttachments::TransformUrlProblems
    end
  end
end
