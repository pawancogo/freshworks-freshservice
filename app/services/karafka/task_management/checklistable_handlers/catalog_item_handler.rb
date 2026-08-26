# frozen_string_literal: true

module Karafka
  module TaskManagement
    module ChecklistableHandlers
      # Thin Karafka-side dispatcher for checklist-template-mapping lifecycle
      # events on +Catalog::Item+. All three events collapse to a single
      # asynchronous enqueue of +TaskManagement::CatalogItemMetaSyncWorker+,
      # which owns the +has_checklist+ flag + +updated_at+ bookkeeping.
      class CatalogItemHandler < BaseHandler
        private

        def handle_checklist_template_mapping_create
          enqueue_meta_sync
        end

        def handle_checklist_template_mapping_update
          enqueue_meta_sync
        end

        def handle_checklist_template_mapping_destroy
          enqueue_meta_sync
        end

        def enqueue_meta_sync
          ::TaskManagement::CatalogItemMetaSyncWorker.enqueue(
            event:              @event,
            checklistable_type: checklistable_type,
            checklistable_id:   checklistable_id,
            mapping_updated_at: @payload.dig('model_properties', 'updated_at'),
            actor_id:           actor_id
          )
        end
      end
    end
  end
end
