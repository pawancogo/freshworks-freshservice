# frozen_string_literal: true
module Workflow
  module Executors
    class ConditionExecutor < BaseExecutor
      def execute_child_call
        is_a_match = condition_matches?
        [evaluate_on, next_node(is_a_match)]
      end

      private

      def condition_matches?
        if node.data&.dig(:exp).present?
          executor = Workflow::Executors::NodeExecutorFactory.get_executor(:expression).new(
            {
              current_node: current_node,
              evaluate_on: evaluate_on,
              workflow: workflow,
              doer: doer,
              flow_root: flow_root,
              context_manager: context_manager
            }
          )
          is_a_match = executor.condition_node_eval
        else
          set_active_context
          resolve_rhs_placeholder_value(node, evaluate_on)
          is_a_match = node.matches?(evaluate_on)
        end
        log_node_execution(node_type: :condition, evaluate_on: evaluate_on, workflow: workflow, wf_node: current_node, data: { r: is_a_match, data: node.data&.keys&.first }, event_id: id)
        log_infos("result #{is_a_match}")
        is_a_match
      ensure
        evaluate_on.remove_instance_variable(:@active_context_selector) if evaluate_on.instance_variable_defined?(:@active_context_selector)
      end

      def set_active_context
        if workflow.subflow?
          evaluate_on.instance_variable_set(:@active_context_selector, :@subflow_meta)
        elsif workflow.loop_block?
          evaluate_on.instance_variable_set(:@active_context_selector, :@loop_block_meta)
        else
          evaluate_on.instance_variable_set(:@active_context_selector, :@workflow_meta)
        end
      end

      def next_node(is_a_match)
        flow_root.flow[current_node][(is_a_match && 1) || 0]
      end

      def resolve_rhs_placeholder_value(condition_object, evaluate_on)
        condition_list = extract_condition_list(condition_object)
        condition_list.each do |condition|
          if resolvable?(condition[:rhs_parent_value], condition[:rhs_field_type])
            condition[:value] = resolve_placeholder_value(condition, evaluate_on)
          elsif condition[:name].eql?('associated_journey') && !Account.current.esm_workflow_journeyid_migration?
            resolve_journey_placeholder_value(condition)
          elsif condition[:name].eql?('requested_catalog_items')
            condition[:subconditions].each do |_item_id, item_conditions|
              item_conditions.each do |subcondition|
                subcondition[:value] = resolve_placeholder_value(subcondition, evaluate_on) if resolvable?(subcondition[:rhs_parent_value], subcondition[:rhs_field_type])
              end
            end
          end
        end
      end

      def resolvable?(parent_value, field_type)
        parent_value.present? && (field_type == 'date' || field_type == 'date_time')
      end

      def extract_condition_list(condition_node)
        return if condition_node[:data].nil?
        condition_node[:data][:any] || condition_node[:data][:all]
      end

      def resolve_journey_placeholder_value(condition)
        journey_ids = JourneyService::Utils.get_associated_journey_ids(condition[:value]).map(&:to_s)
        condition[:value] = condition[:value].is_a?(Array) ? journey_ids : journey_ids.first
      end

      def resolve_placeholder_value(condition, evaluate_on)
        result = decode_node(construct_decode_params(condition), evaluate_on)
        condition[:value] = parse_time_value(result[0][:value])
      end

      def construct_decode_params(condition)
        params = { value: condition[:value], parent_value: condition[:rhs_parent_value] }
        if condition.key?(:sr_fields)
          params[:item_id] = condition[:rhs_item_id]
          params[:sr_fields] = condition[:sr_fields]
        end
        params[:parent_type] = condition[:rhs_parent_type] if condition.key?(:rhs_parent_type)
        params.with_indifferent_access
      end
    end
  end
end
