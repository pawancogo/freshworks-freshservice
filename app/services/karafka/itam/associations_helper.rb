# frozen_string_literal: true

module Karafka
  module Itam
    module AssociationsHelper
      # Configuration for different association types
      # Defaults: type_column: :item_type, id_column: :item_id, 
      #           active_constant: :ITEM_TYPE, archived_constant: :ARCHIVED_ITEM_TYPE
      ASSOCIATION_CONFIGS = {
        tpcr: {
          model_class: -> { ::Itam::Cmdb::Request },
          type_transform: ->(type) { type.pluralize } # TPCR requires pluralized type
        },
        po: {
          model_class: -> { ::Pom::PurchaseOrderAssociation },
          type_column: :module_id, # Override: uses module_id instead of item_type
          active_constant: :MODULE_TYPES, # Override: different constant names
          archived_constant: :ARCHIVED_MODULE_TYPES
        },
        contract: {
          model_class: -> { ::Cmdb::ContractItem }
        }
      }.freeze

      # Default configuration values
      ASSOCIATION_DEFAULTS = {
        type_column: :item_type,
        id_column: :item_id,
        active_constant: :ITEM_TYPE,
        archived_constant: :ARCHIVED_ITEM_TYPE
      }.freeze


      private

      def check_for_active_associations(entity_name:, model:, archived: false)
        ASSOCIATION_CONFIGS.keys.any? do |association_type|
          association_exists?(association_type, :active, entity_name: entity_name, model: model, archived: archived)
        end
      end

      def check_for_archived_associations(entity_name:, model:, archived: false)
        ASSOCIATION_CONFIGS.keys.any? do |association_type|
          association_exists?(association_type, :archived, entity_name: entity_name, model: model, archived: archived)
        end
      end

      # Generic method to check if an association exists
      # @param association_type [Symbol] One of :tpcr, :po, :contract
      # @param state [Symbol] Either :active or :archived
      # @param entity_name [String] The entity type (e.g., 'device', 'resource')
      # @param model [Hash] The model data from the event
      # @param archived [Boolean] Whether this is for an archived entity
      def association_exists?(association_type, state = :active, entity_name:, model:, archived: false)
        config = resolved_config(association_type)
        return false unless config

        item_type_id = fetch_item_type_id(association_type, state, entity_name: entity_name)
        return false unless item_type_id

        model_class = config[:model_class].call
        item_id = archived ? model['archivedobject_id'] : model['id']
        
        model_class.exists?(
          config[:type_column] => item_type_id,
          config[:id_column] => item_id
        )
      end



      # Fetch the item type ID for a given association and state
      # @param association_type [Symbol] One of :tpcr, :po, :contract
      # @param state [Symbol] Either :active or :archived
      # @param entity_name [String] The entity type (e.g., 'device', 'resource')
      def fetch_item_type_id(association_type, state = :active, entity_name:)
        config = resolved_config(association_type)
        return nil unless config

        constant_name = state == :active ? config[:active_constant] : config[:archived_constant]
        model_class = config[:model_class].call
        
        # Apply type transformation if configured (e.g., pluralize for TPCR)
        type_key = state == :active ? entity_name : "archived_#{entity_name}"
        type_key = config[:type_transform].call(type_key) if config[:type_transform]
        
        model_class.const_get(constant_name).with_indifferent_access[type_key]
      end

      # Resolve configuration by merging defaults with overrides
      def resolved_config(association_type)
        config = ASSOCIATION_CONFIGS[association_type]
        return nil unless config

        ASSOCIATION_DEFAULTS.merge(config)
      end
    end
  end
end
