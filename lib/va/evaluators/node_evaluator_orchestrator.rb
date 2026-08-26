# frozen_string_literal: true

# ============================================================================
# ADDING NEW OBJECT EVALUATORS
# ============================================================================
#
# To add a new evaluator that works with NodeEvaluatorOrchestrator, follow these steps:
#
# 1. REGISTER THE EVALUATOR IN ObjectTypeRegistry
#    Add your evaluator to the EVALUATOR_MAP in lib/va/evaluators/object_type_registry.rb:
#
#    EVALUATOR_MAP = {
#      # ... existing entries ...
#      new_objects: NewObjectEvaluator,  # Add this line
#    }.freeze
#
# 2. ADD LOOKUP SOURCE ENTRY
#    Add the corresponding entry to LOOKUP_SOURCE in lib/itil/business_object/bo_constants.rb:
#
#    LOOKUP_SOURCE = [
#      # ... existing entries ...
#      { name: :new_object, label: 'New Objects', id: 8, reader_name: 'new_objects', mod: 'NewObjectModel', lego_id: 9 }
#    ]
#
# 3. CREATE THE EVALUATOR CLASS
#    Create your evaluator class inheriting from ObjectEvaluatorBase:
#
#    class NewObjectEvaluator < ObjectEvaluatorBase
#      include Workflow::Evaluators::Helpers
#      include CommonObjectEvaluatorMixin
#
#      # Enable dynamic lookup (recommended)
#      def use_dynamic_lookup?
#       true
#      end
#
#      # Configure fetch strategy
#      def fetch_strategy
#       :model  # or :account, :scoper, or use custom fetch
#      end
#
#      # Optional: Override model name if different from LOOKUP_SOURCE
#      def evaluate_model_name
#       "CustomModel"  # Only if different from LOOKUP_SOURCE[:mod]
#      end
#
#      # Optional: Configure other evaluator-specific behavior
#      def blueprint_class
#       NewObjectBlueprint
#      end
#    end
#
# 4. USAGE WITH ORCHESTRATOR
#    Once registered, your evaluator can be used through the orchestrator:
#
#    orchestrator = NodeEvaluatorOrchestrator.new(evaluate_on)
#    results = orchestrator.evaluate(:new_objects, filter_condition, sort_order, object_ids)
#
# NOTES:
# - The evaluator will automatically get evaluate_object_type and evaluate_model_name
#   from LOOKUP_SOURCE if use_dynamic_lookup? returns true
# - Use the override system for special cases (like custom model names)
# - The orchestrator will automatically find and instantiate your evaluator
# - All error handling and logging is handled by the orchestrator
#
# ============================================================================
# ADDING NEW FIELD EVALUATORS
# ============================================================================
#
# Field evaluators handle evaluation of specific field types within modules
# (tickets, problems, changes, releases, etc.). They inherit from FieldEvaluatorBase
# and work with field configurations, not object models.
#
# To add a new field evaluator, follow these steps:
#
# 1. REGISTER THE FIELD EVALUATOR IN ObjectTypeRegistry
#    Add your field evaluator to the EVALUATOR_MAP in lib/va/evaluators/object_type_registry.rb:
#
#    EVALUATOR_MAP = {
#      # ... existing entries ...
#      new_module_fields: NewModuleFieldEvaluator,  # Add this line
#    }.freeze
#
# 2. CREATE THE FIELD EVALUATOR CLASS
#    Create your field evaluator class inheriting from FieldEvaluatorBase:
#
#    class NewModuleFieldEvaluator < FieldEvaluatorBase
#      include Workflow::Evaluators::Helpers
#
#      # Define the field collection name (used for caching)
#      def field_collection_name
#       "new_module"  # e.g., "ticket", "problem", "change", "release"
#      end
#
#      # Define the default entity type for field options
#      def default_entity_type
#       "new_module"  # e.g., "ticket", "problem", "change", "release"
#      end
#
#      private
#
#      # Implement field-specific option retrieval
#      # This is the core method that determines how field options are fetched
#      def get_field_options(field, account, workspace)
#       field_type = field.field_type
#
#       # Handle picklist field types (custom dropdowns)
#       return get_picklist_values(field) if PICKLIST_FIELD_TYPES.include?(field_type)
#
#       # Try common field options first (status, priority, impact, etc.)
#       common_options = get_common_field_options(field_type, field, account, workspace, "new_module")
#       return common_options if common_options.present?
#
#       # Handle module-specific field types
#       handle_module_specific_field(field_type, account)
#      end
#
#      # Handle module-specific field types
#      def handle_module_specific_field(field_type, account)
#       case field_type
#       when "default_new_module_type"
#         get_new_module_type_options(account)
#         when "default_priority"
#           get_priority_options(account, "new_module")
#         else
#        []
#       end
#      end
#
#      # Get module-specific type options
#      def get_new_module_type_options(account = nil)
#       account ||= Account.current
#       # Implementation for getting type options
#       # e.g., account.new_module_types_from_cache.map { |c| [c.value, c.id] }
#      end
#    end
#
# 3. USAGE WITH ORCHESTRATOR
#    Once registered, your field evaluator can be used through the orchestrator:
#
#   # For object evaluation
#    evaluator = Va::Evaluators::NodeEvaluatorOrchestrator.new(nil, nil, evaluate_on, nil, nil)
#    evaluator.evaluate(:service_request_fields, [{"name" => "id", "operator" => "includes", "parent_value" => "service_request_fields", "value" => "cf_level_1_1", "item_id" => 9}], {},  ["cf_level_1_1"])
#
#   # For field evaluation
#   evaluator = Va::Evaluators::NodeEvaluatorOrchestrator.new(nil, nil, evaluate_on, nil, nil)
#   evaluator.evaluate(["msf_untitled_1"], [{"name": "id", "operator": "includes", "parent_value": "ticket_fields","value": "msf_untitled_1"}], {})
#
# FIELD EVALUATOR EXAMPLES:
# - TicketFieldEvaluator: Handles ticket field evaluations (category, priority, etc.)
# - ProblemFieldEvaluator: Handles problem field evaluations (priority, impact, etc.)
# - ChangeFieldEvaluator: Handles change field evaluations (change_type, risk, etc.)
# - ReleaseFieldEvaluator: Handles release field evaluations (release_type, etc.)
# - TaskFieldEvaluator: Handles task field evaluations
# - ServiceRequestFieldEvaluator: Handles service request field evaluations
#
# FIELD EVALUATOR PATTERN:
# - Inherit from FieldEvaluatorBase (not ObjectEvaluatorBase)
# - Implement field_collection_name() and default_entity_type()
# - Implement get_field_options() for field-specific logic
# - Use get_common_field_options() for standard field types
# - Handle module-specific field types in custom methods
# - Work with field configurations and picklist values
# - The orchestrator will automatically find and instantiate your field evaluator
# - All error handling and logging is handled by the orchestrator
#
# @author Arun
module Va
  module Evaluators
    class NodeEvaluatorOrchestrator
      include Va::Evaluators::DataProjectionStrategy
      include Va::Evaluators::EvaluatorContextMixin

      # ============================================================================
      # PUBLIC METHODS
      # ============================================================================

      # Main evaluation method that orchestrates the evaluation process
      # This method determines the appropriate evaluator type and delegates the
      # evaluation to the correct evaluator instance.
      #
      # @param evaluate_type [Symbol, String] The type of evaluation to perform
      #   - Object evaluations: :tickets, :assets, :users, etc.
      #   - Field evaluations: :ticket_fields, :service_request_fields, etc.
      # @param filter_condition [Hash, Array] The filter conditions to apply
      # @param sort_order [Hash] The sort order configuration
      #   - :sort_by [String] Field to sort by
      #   - :order_by [String] Sort direction (asc, desc)
      # @param object_ids [Array<Integer>, nil] Array of object IDs (for object evaluations)
      # @param projection_strategy [Symbol, String] The projection strategy to use
      #   - :full - Extract all available data (default)
      #   - :minimal - Extract only essential data
      #   - :custom - Custom extraction strategy
      # @return [Array] Array of evaluated results
      # @raise [StandardError] If evaluation fails
      def evaluate(evaluate_type, filter_condition, sort_order, object_ids = nil, projection_strategy = :full)
        Rails.logger.info "[NODE_EVALUATOR_ORCHESTRATOR] evaluating for evaluate_type: #{evaluate_type} and filter_condition: #{filter_condition} and sort_order: #{sort_order} and object_ids: #{object_ids} and projection_strategy: #{projection_strategy}"
        return [] if evaluate_on.blank? || evaluate_type.blank?
        symbol_type = evaluate_type.is_a?(Symbol) ? evaluate_type : evaluate_type.to_sym
        projection_strategy = projection_strategy.to_sym if projection_strategy.is_a?(String)
        evaluator = ObjectTypeRegistry.evaluator_for(symbol_type, flow_root, workflow, evaluate_on, doer, execution_job_id, original_evaluate_on)
        Rails.logger.info "[NODE_EVALUATOR_ORCHESTRATOR] symbol_type: #{symbol_type} and evaluator: #{evaluator} and projection_strategy: #{projection_strategy}"
        evaluator.evaluate(object_ids, filter_condition, sort_order, projection_strategy)
      rescue ObjectEvaluatorBase::EvaluationError => e
        Rails.logger.error "Object mismatch error in NodeEvaluatorOrchestrator: #{e.message}"
        NewRelic::Agent.notice_error(e, {
          context: {
            evaluate_type: evaluate_type,
            object_ids: object_ids&.size,
            projection_strategy: projection_strategy
          }
        })
        raise e
      rescue ArgumentError, TypeError => e
        # Handle input validation errors specifically
        Rails.logger.error "Input validation error: #{e.message}"
        NewRelic::Agent.notice_error(e)
        raise e
      rescue StandardError => e
        Rails.logger.error "Evaluation failed in NodeEvaluatorOrchestrator: #{e.message}"
        NewRelic::Agent.notice_error(e, {
          context: {
            evaluate_type: evaluate_type,
            error_class: e.class.name
          }
        })
        raise e
      end

      # ============================================================================
      # PRIVATE METHODS
      # ============================================================================

      private

      # Validates the evaluate_on parameter
      # Ensures that the evaluation context is present and valid
      #
      # @raise [StandardError] If evaluate_on is nil or empty
      def validate_evaluate_on!
        Rails.logger.info "[NODE_EVALUATOR_ORCHESTRATOR] validating evaluate_on for evaluate_on: #{evaluate_on}"
        return if evaluate_on.present?
        raise StandardError, "evaluate_on cannot be nil or empty"
      end

      # ============================================================================
      # UTILITY METHODS
      # ============================================================================

      # Lists all available projection strategies
      # This method returns a comprehensive hash of all available projection strategies
      # including both standard and custom strategies.
      #
      # @return [Hash] Hash of all available strategies with descriptions
      def available_projection_strategies
        PROJECTION_STRATEGIES.merge(CUSTOM_PROJECTIONS)
      end

      # This method checks whether a given projection strategy is valid and available
      # for use in evaluations. It handles both standard and custom strategies.
      #
      # @param strategy_name [Symbol, String] The projection strategy name to validate
      # @return [Boolean] True if strategy exists and is valid, false otherwise
      # @example
      #   NodeEvaluatorOrchestrator.valid_projection_strategy?(:full)     # => true
      #   NodeEvaluatorOrchestrator.valid_projection_strategy?(:invalid)  # => false
      def valid_projection_strategy?(strategy_name)
        return false if strategy_name.nil? || strategy_name.to_s.strip.empty?
        strategy_name = strategy_name.to_sym
        PROJECTION_STRATEGIES.key?(strategy_name) || CUSTOM_PROJECTIONS.key?(strategy_name)
      end
    end
  end
end
