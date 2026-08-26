# frozen_string_literal: true

module Va
  module Evaluators
    class ProblemFieldEvaluator < FieldEvaluatorBase
      include Workflow::Evaluators::Helpers

      # Problem-specific field type constants
      PROBLEM_SPECIFIC_FIELDS = {
        DEFAULT_PRIORITY => :priorities_list_name,
        DEFAULT_IMPACT => :impact_list_name
      }.freeze

      # Usage :
      # evaluator = Va::Evaluators::ProblemFieldEvaluator.new(Itil::Problem.last)
      # evaluator.evaluate(["priority"], [{"parent_value": "problem_fields","value": "priority"}], {})
      protected

      # @return [String] The field collection name for problem fields
      def field_collection_name
        "problem"
      end

      # @return [String] The default entity type for problem fields
      def default_entity_type
        "problem"
      end

      private

      # Gets field options for problem fields
      # @param problem_field [Object] The problem field object
      # @param account [Account] The current account
      # @param workspace [Workspace] The current workspace
      # @return [Array] Array of field options
      def get_field_options(problem_field, account, workspace)
        Rails.logger.info "[PROBLEM_FIELD_EVALUATOR] getting field options for problem_field: #{problem_field} and account: #{account} and workspace: #{workspace}"
        field_type = problem_field.field_type
        # Try common field options first
        common_options = get_common_field_options(field_type, problem_field, account, workspace, "problem")
        return common_options if common_options.present?
        Rails.logger.info "[PROBLEM_FIELD_EVALUATOR] common_options: #{common_options}"
        Rails.logger.info "[PROBLEM_FIELD_EVALUATOR] handling problem-specific field for field_type: #{field_type}"
        # Handle problem-specific field types
        handle_problem_specific_field(field_type)
      end

      # Handles problem-specific field types
      # @param field_type [String] The field type
      # @return [Array] Array of field options
      def handle_problem_specific_field(field_type)
        Rails.logger.info "[PROBLEM_FIELD_EVALUATOR] handling problem-specific field for field_type: #{field_type}"
        case field_type
        when *PROBLEM_SPECIFIC_FIELDS.keys
          get_problem_constant_options(PROBLEM_SPECIFIC_FIELDS[field_type])
        else
          []
        end
      end

      # Gets options from problem constants
      # @param constant_method [Symbol] The constant method to call
      # @return [Array] Array of field options
      def get_problem_constant_options(constant_method)
        Rails.logger.info "[PROBLEM_FIELD_EVALUATOR] getting problem constant options for constant_method: #{constant_method}"
        return [] unless defined?(Itil::ProblemConstants)
        return [] unless Itil::ProblemConstants.respond_to?(constant_method)
        begin
          Itil::ProblemConstants.send(constant_method)
        rescue => e
          Rails.logger.warn "Failed to get problem constant options for #{constant_method}: #{e.message}"
          []
        end
      end
    end
  end
end
