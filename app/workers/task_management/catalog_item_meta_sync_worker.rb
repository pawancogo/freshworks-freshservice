# frozen_string_literal: true

# Async worker that syncs checklist meta on a +Catalog::Item+ in response to a
# checklist-template-mapping lifecycle event fanned out through Karafka.

module TaskManagement
  class CatalogItemMetaSyncWorker < BaseWorker
    sidekiq_options queue: :catalog_item_meta_sync, retry: 3, backtrace: 10

    EVENT_CREATE  = 'checklist_template_mapping_create'
    EVENT_UPDATE  = 'checklist_template_mapping_update'
    EVENT_DESTROY = 'checklist_template_mapping_destroy'

    def self.enqueue(args = {})
      SidekiqWorker.enqueue(self, args)
    end

    def perform(args)
      args = args.with_indifferent_access
      return if args[:checklistable_id].blank?

      mapping_ts = args[:mapping_updated_at]
      return if mapping_ts.blank?

      catalog_item = Catalog::Item.find_by(id: args[:checklistable_id])
      # Destroy is the only event where "catalog item already gone" is an
      # expected state (the item may have been deleted independently); bail
      # silently. For create / update we deliberately don't guard so a truly
      # missing catalog item surfaces as a Sidekiq error (data/race issue).
      return if args[:event] == EVENT_DESTROY && catalog_item.nil?
      bind_workspace_current(catalog_item&.workspace_id)
      bind_user_current(args[:actor_id])

      catalog_item.assign_attributes(
        has_checklist: desired_has_checklist(catalog_item, args),
        updated_at: mapping_ts
      )
      catalog_item.save! if catalog_item.changed?
    end

    private

    def bind_workspace_current(workspace_display_id)
      return if workspace_display_id.blank?

      workspace = Account.current.workspaces_from_cache_by_display_ids[workspace_display_id.to_i]
      workspace&.make_current
    end

    def bind_user_current(actor_id)
      return if actor_id.blank?

      user = User.find_by(id: actor_id)
      user.make_current if user.present? && !user.system_user?
    end

    # create / update -> a mapping exists, flag is true.
    # destroy -> re-query task-service; true iff other mappings still cover
    # the item, false when it was the last one.
    def desired_has_checklist(catalog_item, args)
      return true unless args[:event] == EVENT_DESTROY

      mappings_remaining?(catalog_item, args[:checklistable_type], args[:checklistable_id])
    end

    def mappings_remaining?(catalog_item, checklistable_type, checklistable_id)
      body = ::TaskManagement::Service.fetch_checklist_template_mappings(
        workspace_id: catalog_item.workspace_id,
        checklistable_type: checklistable_type,
        checklistable_id: checklistable_id
      )
      Array(body && body['checklist_template_mappings']).any?
    end
  end
end
