# frozen_string_literal: true

module Workflow
  module Evaluators
    # ParserEvaluator is responsible for evaluating and filtering objects using parser logic within workflow nodes.
    # It extends BaseEvaluator and adds support for resolving values using JsonDrop and parsing JSON results.
    #
    # @example Filtering with JsonDrop
    #   evaluator = Workflow::Evaluators::ParserEvaluator.new
    #   filter_condition = { name: 'foo.bar' }
    #   result = evaluator.filter_objects(objects, evaluate_on, filter_condition, nil)
    #
    # @example Parsing JSON values
    #   json_string = '[{"foo": "bar"}]'
    #   values = evaluator.get_values(json_string)
    #   # => [{ 'foo' => 'bar' }]
    class ParserEvaluator < BaseEvaluator
      # Filters objects based on the filter_condition and resolves values using JsonDrop if applicable.
      #
      # @param objects [Object] The objects to filter (structure depends on workflow context)
      # @param evaluate_on [Object] The evaluation context
      # @param filter_condition [Hash] The filter condition, expects :name key (dot notation supported)
      # @param sort_order [Object, nil] Optional sort order (not used in this implementation)
      # @return [Object, nil] The resolved value if JsonDrop, otherwise nil
      def filter_objects(objects, filter_condition, sort_order)
        node_value = super
        return [] if node_value.blank?
        column_name = filter_condition[:name]
        column_name = column_name.split('.')
        match_value = node_value.resolve_path(column_name) if node_value.is_a?(JsonDrop)
        match_value
      end

      # Parses a JSON string into Ruby objects if present.
      #
      # @param filtered_objects [String, nil] JSON string to parse
      # @return [Object, nil] Parsed Ruby object or nil if input is blank
      def get_values(filtered_objects)
        return JSON.parse(filtered_objects) if filtered_objects.present?
      end
    end
  end
end

# filter_data = {
#   "evaluate_on": "50001",
#   "name": "root.tickets",
#   "parent_type": "parser",
#   "parent_value": "50001",
#   "multilevel_key": "P1 - parser",
#   "multilevel_label": "P1.root.tickets"
# }.with_indifferent_access
# klass = Va::Evaluators::ObjectTypeRegistry.evaluator_for(filter_data[:parent_type])
# klass.evaluate(Array(filter_data[:name]), evaluate_on, filter_data , {})
