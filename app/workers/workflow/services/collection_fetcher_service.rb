# frozen_string_literal: true

module Workflow
  module Services
    # Service to fetch collections for workflow subflows based on filter data and policies.
    #
    # @example
    #   service = Workflow::Services::CollectionFetcherService.new(evaluate_on: obj, subflow_def: defn)
    #   service.resolve
    class CollectionFetcherService
      EVALUATOR_POLICIES = {
        'ticket_fields' => ::Workflow::EvaluatorPolicies::TicketFieldPolicy,
        'change_fields' => ::Workflow::EvaluatorPolicies::ChangeFieldPolicy,
        'sr_lookup_fields' => ::Workflow::EvaluatorPolicies::ServiceItemFieldPolicy,
        'ticket' => ::Workflow::EvaluatorPolicies::AssociatedEntityPolicy,
        'problem' => ::Workflow::EvaluatorPolicies::AssociatedEntityPolicy,
        'change' => ::Workflow::EvaluatorPolicies::AssociatedEntityPolicy,
        'release' => ::Workflow::EvaluatorPolicies::AssociatedEntityPolicy,
      }.freeze

      EVALUATOR_NAME_MAP = {
        tickets_caused: :tickets,
        minor_tickets: :tickets,
        successor_tickets: :tickets,
        itil_problems: :problems,
        itil_changes: :changes,
        itil_change_causes: :changes,
        itil_tasks: :tasks,
        config_items: :assets,
        tickets: :tickets
      }

      FIELD_SOURCE = [:ticket_fields, :change_fields, :sr_lookup_fields]

      attr_reader :evaluate_on, :subflow_def, :execution_job_id, :filter_data, :workflow, :doer

      def initialize(evaluate_on:, subflow_def:, execution_job_id: nil, doer: nil)
        @evaluate_on = evaluate_on
        @subflow_def = subflow_def
        @execution_job_id = execution_job_id
        @filter_data = subflow_def.loop_data.with_indifferent_access
        @doer = doer
        @workflow = subflow_def.workflow
      end

      # Resolves the collection for the workflow subflow based on filter data and evaluator policies.
      #
      # @return [Array] the resolved collection or an empty array if not applicable
      def resolve
        policy = build_policy
        transformed_data = policy.transform_filter_data
        return [] if transformed_data.dig(0, :value).blank? && policy.is_a?(Workflow::EvaluatorPolicies::AssociatedEntityPolicy)

        orchestrator = build_orchestrator
        filter_name, object_ids = filter_name_and_object_ids
        result = orchestrator.evaluate(filter_name, transformed_data, {}, object_ids)
        policy.handle_result(result)
      rescue => e
        ::Utils::TaggedLogger.info("message = Error resolving data: #{e.message}", self.class.name, execution_job_id, sout: 1)
        raise
      end

      private

      def build_policy
        policy_class = EVALUATOR_POLICIES.fetch(filter_data[:parent_type], ::Workflow::EvaluatorPolicies::EvaluatorPolicy)
        policy_class.new(evaluate_on: evaluate_on, filter_data: filter_data)
      end

      def build_orchestrator
        Va::Evaluators::NodeEvaluatorOrchestrator.new(subflow_def, workflow, evaluate_on, doer, execution_job_id)
      end

      def filter_name_and_object_ids
        filter_name = EVALUATOR_NAME_MAP.fetch(filter_data[:name].to_sym, filter_data[:parent_type].to_sym)
        object_ids = FIELD_SOURCE.include?(filter_name) ? Array(filter_data[:name]) : nil
        [filter_name, object_ids]
      end
    end
  end
end
