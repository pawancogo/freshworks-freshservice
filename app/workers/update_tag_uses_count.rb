# frozen_string_literal: true
class UpdateTagUsesCount < BaseWorker
  sidekiq_options queue: :bulk_tag_update, retry: 1

  def perform(args)
    Current::MigrationQueue.enable_migration_queue!

    Rails.logger.info "Process tagusescount for account: #{Account.current.id} , tags - #{args[:tag_ids]}"
    return if args[:tag_ids].blank?

    Account.current.tags.where(id: args[:tag_ids]).find_each(batch_size: 100) do |tag|
      begin
        tag.tag_uses_count = tag.tag_uses.size
        tag.update_columns(tag_uses_count: tag.tag_uses_count)
        process_tag_callbacks(tag)
      rescue => e
        log_with_tags(e, tag.id)
      end
    end

    clear_tag_caches
  end

  private

  def process_tag_callbacks(tag)
    # push search and central payload directly without enqueuing worker
    tag.generate_event_id
    tag.direct_send_to_esv2('update', true)
    push_tag_to_central(tag)
  end

  def push_tag_to_central(tag)
    central_properties = tag.collect_properties_v2
    central_properties[:event_uuid] = tag.event_uuid
    FreshpipeServices::PushToCentral.new(:central_v2).perform(central_properties)
  end

  def clear_tag_caches
    Account.current.clear_tags_from_cache
    Account.current.workspaces.each { |workspace| workspace.clear_tags_from_cache }
  end

  def log_with_tags(error, tag_id)
    Rails.logger.tagged('BulkTagUpdateFailure') { Rails.logger.error("Exception while updating tag_uses_cout for tag #{tag_id} - #{error.message}") }
  end
end
