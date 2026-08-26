# frozen_string_literal: true
class RefreshInlineAttachments
  class TransformUrlCatalogItems < BaseTransformUrlWorker
    sidekiq_retries_exhausted do |msg, excep|
      refresh_inline_attachment_retry(msg, excep, RefreshInlineAttachments::TransformUrlChanges)
    end

    private

    def process_records
      Account.current.catalog_items.find_in_batches(batch_size: BATCH_SIZE) do |items|
        items.each do |item|
          item_description = item.description.clone
          next unless item_description&.include?(BASE_DOMAIN) || item_description&.include?(@old_domain)
          item.update(description: update_text(item_description, @old_domain, @new_domain))
        end
      end
    end

    def next_worker
      RefreshInlineAttachments::TransformUrlChanges
    end
  end
end
