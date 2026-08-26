# frozen_string_literal: true

module Karafka
  module Itam
    # Generic service to handle all entity archive events
    class EntityArchiveService < SyncService
      include AssociationsHelper

      # Supported archived entity types
      SUPPORTED_ENTITIES = %w[device resource].freeze

      def call
        return unless SUPPORTED_ENTITIES.include?(@entity_name)
        enqueue_archive_worker if check_for_active_associations(entity_name: @entity_name, model: model)
      end

      private
      
      def enqueue_archive_worker
        SidekiqWorker.enqueue(
          ::Itam::AssociationArchivalWorker,
          { item_id: model['id'], archived_obj_id: model['archivedobject_id'], item_type: @entity_name }
        )
      end
    end
  end
end
