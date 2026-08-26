# frozen_string_literal: true
class RefreshInlineAttachments
  class TransformUrlProblems < BaseTransformUrlWorker
    sidekiq_retries_exhausted do |msg, excep|
      refresh_inline_attachment_retry(msg, excep, RefreshInlineAttachments::TransformUrlReleases)
    end

    private

    def process_records
      Account.current.problems.includes(:problem_body).find_in_batches(batch_size: BATCH_SIZE) do |problems|
        problems.each do |problem|
          problem_body = problem.problem_body
          if problem_body&.description_html&.include?(BASE_DOMAIN) || problem_body&.description_html&.include?(@old_domain)
            problem_body_description_html = problem_body.description_html.clone
            problem_body.update(description_html: update_text(problem_body_description_html, @old_domain, @new_domain))
          end
        end
      end
    end

    def next_worker
      RefreshInlineAttachments::TransformUrlReleases
    end
  end
end
