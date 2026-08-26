# frozen_string_literal: true

module Va
  module Evaluators
    # Data projection strategies for evaluators
    module DataProjectionStrategy
      extend ActiveSupport::Concern

      # Predefined projection strategies
      PROJECTION_STRATEGIES = {
        # Minimal data - just id and name
        minimal: {
          blueprint: :workflow_evaluator_id_name_view,
          associations: [],
          include_associations: false,
          custom_fields: false,
          description: 'Minimal data projection with only id and name'
        },

        # Full data - complete object data (default behavior)
        full: {
          attributes: :all,
          associations: :all,
          include_associations: true,
          custom_fields: true,
          description: 'Full data projection with all available fields and associations'
        }
      }.freeze

      # Custom projection for specific use cases
      CUSTOM_PROJECTIONS = {
        # Agent-specific projections (based on actual agent data)
        agent_basic: {
          blueprint: :workflow_evaluator_user_basic_view,
          associations: [:user],
          include_associations: false,
          custom_fields: false,
          description: 'Basic agent information'
        },

        # Asset-specific projections (based on actual asset data)
        asset_basic: {
          blueprint: :workflow_evaluator_asset_basic_view,
          associations: [],
          include_associations: false,
          custom_fields: false,
          description: 'Basic asset information'
        },

        # Requester-specific projections (based on actual requester data)
        requester_basic: {
          blueprint: :workflow_evaluator_user_basic_view,
          associations: [],
          include_associations: false,
          custom_fields: false,
          description: 'Basic requester information'
        },

        # Service item-specific projections (based on actual service item data)
        service_item_basic: {
          blueprint: :workflow_evaluator_service_item_basic_view,
          associations: [],
          include_associations: false,
          custom_fields: false,
          description: 'Basic service item information with item name and cost'
        },

        # Custom object-specific projections (based on actual custom object data)
        custom_object_basic: {
          blueprint: :workflow_evaluator_custom_object_basic_view,
          associations: [],
          include_associations: false,
          custom_fields: false,
          description: 'Basic custom object information'
        }
      }.freeze

      # Gets projection configuration by strategy name
      # @param strategy_name [Symbol, String] The projection strategy name
      # @return [Hash, nil] The projection configuration or nil if not found
      def get_projection_strategy(strategy_name)
        strategy_name = strategy_name.to_sym
        PROJECTION_STRATEGIES[strategy_name] || CUSTOM_PROJECTIONS[strategy_name]
      end

      # Validates if a projection strategy exists
      # @param strategy_name [Symbol, String] The projection strategy name
      # @return [Boolean] True if strategy exists, false otherwise
      def valid_projection_strategy?(strategy_name)
        strategy_name = strategy_name.to_sym
        PROJECTION_STRATEGIES.key?(strategy_name) || CUSTOM_PROJECTIONS.key?(strategy_name)
      end

      # Lists all available projection strategies
      # @return [Hash] Hash of all available strategies with descriptions
      def available_projection_strategies
        PROJECTION_STRATEGIES.merge(CUSTOM_PROJECTIONS)
      end
    end
  end
end
