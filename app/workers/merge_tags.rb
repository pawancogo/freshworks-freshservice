# frozen_string_literal: true
class MergeTags < BaseWorker
  sidekiq_options queue: :merge_tags

  def perform(args)
    begin
      RequestStore.store[:bulk_tag_update] = true
      merge_tags(args[:child_tag_id], args[:parent_tag_id])

      # Destroy the child tag
      Account.current.tags.find_by(id: args[:child_tag_id]).destroy

      # Update tag_uses_count for parent tag
      update_parent_tag(args[:parent_tag_id])

      clear_tag_caches
    rescue => e
      log_with_tags(e)
    ensure
      RequestStore.store[:bulk_tag_update] = false
    end
  end

  private

  def merge_tags(child_tag_id, parent_tag_id)
    new_tag_uses = find_new_tag_uses(child_tag_id, parent_tag_id)
    new_tag_uses.find_in_batches(batch_size: 500) do |tag_uses|
      Helpdesk::TagUse.update_all_in_batches( { tag_id: parent_tag_id }, ['id in (?)', tag_uses.map(&:id)], {
          batch_size: 500, exec_method_name: { push_to_central_v2: nil }
      })

      tag_uses.each do |tag_use|
        next if tag_use.taggable_type.eql?('User')
        tag_use.taggable.generate_event_id
        tag_use.taggable.send_to_esv2(true)
        tag_use.taggable.send(:push_to_central_v2)
      end
    end
  end

  def update_parent_tag(parent_tag_id)
    parent_tag = Account.current.tags.find_by(id: parent_tag_id)
    return unless parent_tag
    parent_tag.update(tag_uses_count: parent_tag.tag_uses.size)
  end

  def clear_tag_caches
    Account.current.clear_tags_from_cache
    Account.current.workspaces.each { |workspace| workspace.clear_tags_from_cache }
  end

  def log_with_tags(error)
    Rails.logger.tagged('BulkTagUpdateFailure') { Rails.logger.error("Error while merging tags: #{Account.current.id} - #{error.message}") }
  end

  def find_new_tag_uses(child_tag_id, parent_tag_id)
    # Load only the tag_uses records that have unique combinations of taggable_id and taggable_type
    # While merging tag_id 2 with tag_id 1, the third tag_use will not be included in the result.
    # tag_id | taggable_id | taggable_type
    # -------|-------------|---------------
    #   2    |      3      |     User
    #   2    |      3      |  Helpdesk::Ticket
    #   1    |      3      |  Helpdesk::Ticket
    #   2    |      4      |  Helpdesk::Ticket

    Helpdesk::TagUse
        .joins("LEFT JOIN helpdesk_tag_uses internal_tag_uses ON
          helpdesk_tag_uses.account_id = internal_tag_uses.account_id
          AND helpdesk_tag_uses.taggable_id = internal_tag_uses.taggable_id
          AND helpdesk_tag_uses.taggable_type = internal_tag_uses.taggable_type
          AND internal_tag_uses.tag_id = #{parent_tag_id}")
        .where('helpdesk_tag_uses.tag_id = ? AND internal_tag_uses.taggable_id IS NULL', child_tag_id)
  end
end
