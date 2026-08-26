# frozen_string_literal: true

module Karafka
  module TaskManagement
    class SyncServiceFactory
      CHECKLISTABLE_HANDLERS = {
        'catalog_item' => ChecklistableHandlers::CatalogItemHandler
      }.freeze

      def self.build(checklistable_type:, event:, payload:)
        handler_class = CHECKLISTABLE_HANDLERS[checklistable_type]
        return unless handler_class

        handler_class.new(event: event, payload: payload)
      end
    end
  end
end
