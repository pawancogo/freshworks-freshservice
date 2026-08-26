# frozen_string_literal: true

module Karafka
  module Itam
    # Generic service to handle all archived entity destroy events
    class ArchiveEntityDestroyService < SyncService
      include AssociationsHelper

      # Supported archived entity types
      SUPPORTED_ENTITIES = %w[device resource].freeze

      def call
        return unless SUPPORTED_ENTITIES.include?(@entity_name)
        enqueue_destroy_worker if check_for_archived_associations(entity_name: @entity_name, model: model, archived: true)
      end

      private

      def enqueue_destroy_worker
        SidekiqWorker.enqueue(
          ::Itam::AssociationDestroyWorker,
          { item_id: model['id'], item_type: @entity_name, archived: true, archived_obj_id: model['archivedobject_id'] }
        )
      end
    end
  end
end
