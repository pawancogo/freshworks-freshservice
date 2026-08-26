# frozen_string_literal: true

module Va
  module Evaluators
    class AssetEvaluator < ObjectEvaluatorBase
      include Workflow::RangeQueryHelper
      include Itil::BusinessObject::Helpers
      include Workflow::Evaluators::Helpers
      include CommonObjectEvaluatorMixin
      include Itil::BusinessObject::BoConstants

      # Usage :
      # evaluator = Va::Evaluators::AssetEvaluator.new(Helpdesk::Ticket.last)
      # evaluator.evaluate(nil, [{"name": "id","operator": "is","value": "responder_id"}], {}, :minimal)
      # Using NodeEvaluatorOrchestrator (updated API):
      # orchestrator = Va::Evaluators::NodeEvaluatorOrchestrator.new(Helpdesk::Ticket.last)
      # orchestrator.evaluate(:assets, [{"name": "id","operator": "is","value": "responder_id"}], {}, nil, :minimal)

      # Performance constants
      ASSET_BATCH_SIZE = 1000

      # Override to specify scoper-based fetching with custom method
      def fetch_strategy
        :scoper
      end

      # Override to specify custom scoper method for assets
      def scoper_method
        :config_items
      end

      # Override to specify asset-specific value extraction
      def use_asset_rendering?
        true
      end

      # Override to specify the blueprint class for assets
      def blueprint_class
        Asset::ConfigItemBlueprint
      end

      # Override to specify the full view name for assets
      def full_view_name
        :workflow_evaluator_view
      end
    end
  end
end
