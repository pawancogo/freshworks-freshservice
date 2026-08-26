# frozen_string_literal: true

class RefreshInlineAttachments
  class TransformUrlCatalogRequestedItemAdditionalValues < BaseTransformUrlWorker
    sidekiq_retries_exhausted do |msg|
      notify_on_retries_exhausted('Refresh Inline Attachments Catalog::RequestedItemAdditionalValueExt exhausted', msg['args'].inspect)
    end

    private

    def process_records
      # Process all catalog_requested_item_additional_value_exts records
      Account.current.catalog_requested_item_additional_value_exts.find_in_batches(batch_size: BATCH_SIZE) do |additional_values|
        additional_values.each do |additional_value|
          # Iterate through richtext_ri_01 to richtext_ri_10 columns
          update = Catalog::ItemConstants::RICH_TEXT_FIELDS.each_with_object({}) do |column_name, attrs|
            column_value = additional_value.send(column_name)

            # Check if the column has content and contains inline attachments
            next unless column_value.present? && (column_value.include?(BASE_DOMAIN) || column_value.include?(@old_domain))

            # Note: update_text already duplicates the string internally, so no need to clone
            attrs[column_name] = update_text(column_value, @old_domain, @new_domain)
          end

          # Update the record if any richtext fields need updating
          additional_value.update(update) if update.present?
        end
      end
    end

    def next_worker
      # Return nil since this is the last worker in the chain
      nil
    end

    def enqueue_next_worker(args)
      # Do nothing, as this is the last worker in the chain
      Rails.logger.info 'Last refresh inline attachment worker completed. No further workers enqueued.'
    end
  end
end
