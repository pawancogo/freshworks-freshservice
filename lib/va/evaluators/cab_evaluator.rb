# frozen_string_literal: true

module Va
  module Evaluators
    class CabEvaluator < ObjectEvaluatorBase
      include Workflow::Evaluators::Helpers
      include CommonObjectEvaluatorMixin

      # Usage :
      # evaluator = Va::Evaluators::CabEvaluator.new(Helpdesk::Ticket.last)
      # evaluator.evaluate(nil, [{"name": "id","operator": "is","parent_value": "ticket_fields","value": "group_id"}], {})

      # Fetches CAB objects for evaluation as an ActiveRecord::Relation.
      # @param object_ids [Array<Integer>, nil] Array of CAB ids, or nil/empty for all.
      # @return [ActiveRecord::Relation] A relation for the selected CABs.
      def fetch_objects(object_ids)
        Rails.logger.info "[CAB_EVALUATOR] fetching objects for object_ids: #{object_ids} and evaluate_on: #{evaluate_on}"
        common_fetch_account_objects(object_ids, :cabs)
      end

      # Extracts values from filtered CABs efficiently.
      # @param filtered_objects [ActiveRecord::Relation] The filtered CABs.
      # @return [Array<Hash>] Array of CAB attributes with id and name.
      def get_values(filtered_objects, projection_strategy = :full)
        Rails.logger.info "[CAB_EVALUATOR] getting values for filtered_objects: #{filtered_objects.inspect} and projection_strategy: #{projection_strategy}"
        return [] if filtered_objects.blank?
        results = []
        Rails.logger.info "[CAB_EVALUATOR] results: #{results}"
        filtered_objects.each_slice(1000) do |batch_objects|
          batch_objects.each do |cab|
            next if cab.blank?
            results << { id: cab.id, name: cab.name }.as_json
          end
        end
        Rails.logger.info "[CAB_EVALUATOR] results: #{results}"
        results
      end
    end
  end
end
