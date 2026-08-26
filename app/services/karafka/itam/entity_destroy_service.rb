# frozen_string_literal: true

module Karafka
  module Itam
    # Generic service to handle all entity destroy events
    class EntityDestroyService < SyncService
      include AssociationsHelper

      # Supported entity types extracted from event names
      SUPPORTED_ENTITIES = %w[device asset resource businessservice part].freeze

      # Only specify overrides and special configurations
      ENTITY_OVERRIDES = {
        'businessservice' => { type: 'business_service', only_usecase: :tpcr },
        'part' => { only_usecase: :po }
      }.freeze

      def call
        return unless SUPPORTED_ENTITIES.include?(@entity_name)
        
        # Apply entity name override if configured
        effective_entity_name = ENTITY_OVERRIDES.dig(@entity_name, :type) || @entity_name

        enqueue_destroy_worker(effective_entity_name) if should_destroy?(@entity_name)
      end

      private

      def should_destroy?(entity_name)
        override = ENTITY_OVERRIDES[entity_name]
        
        if override&.key?(:only_usecase)
          association_exists?(override[:only_usecase], :active, entity_name: override[:type] || entity_name, model: model)
        else
          check_for_active_associations(entity_name: entity_name, model: model)
        end
      end

      def enqueue_destroy_worker(entity_type)
        SidekiqWorker.enqueue(
          ::Itam::AssociationDestroyWorker,
          { item_id: model['id'], item_type: entity_type }
        )
      end
    end
  end
end
