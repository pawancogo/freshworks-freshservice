# frozen_string_literal: true

# Object Evaluator Base Class
#
# This is the base class for all object evaluators used by the workflow engine.
# It provides a framework for evaluating, filtering, and sorting objects based on
# various conditions and criteria. The class is designed to handle large datasets
# efficiently with optimized sorting algorithms and memory management.
#
# Key Features:
# - Abstract base class for object evaluation
# - Optimized sorting for large datasets (1M+ objects)
# - Support for multiple field types (service requests, tickets, assets, etc.)
# - Memory-efficient batch processing
# - Comprehensive validation and error handling
# - Flexible projection strategies for data extraction
#
# Usage:
#   class MyObjectEvaluator < Va::Evaluators::ObjectEvaluatorBase
#     def filter_objects(object_ids, filter_condition, sort_order)
#       # Implementation for filtering objects
#     end
#
#     def get_values(filtered_objects, projection_strategy = :full)
#       # Implementation for extracting values
#     end
#   end
#
#   evaluator = MyObjectEvaluator.new(nil, nil, evaluate_on, nil, nil)
#   results = evaluator.evaluate(object_ids, conditions, sort_order)
#
# @author Arun
module Va
  module Evaluators
    class ObjectEvaluatorBase
      # Include required modules for functionality
      include Workflow::RangeQueryHelper      # Provides range query utilities
      include Itil::BusinessObject::Helpers   # Business object helper methods
      include Workflow::Evaluators::Helpers   # Workflow evaluation helpers
      include Va::Util                        # Virtual Agent utility methods
      include DataProjectionStrategy          # Data projection strategies
      include CommonObjectEvaluatorMixin      # Common evaluator functionality
      include Va::Evaluators::EvaluatorContextMixin # Initializers
      include Va::Evaluators::DynamicLookupMixin # Dynamic lookup functionality

      # ============================================================================
      # ERROR CLASSES
      # ============================================================================
      # Base error class for all evaluation-related errors
      class EvaluationError < StandardError; end
      # Raised when object_ids parameter is invalid
      class InvalidObjectIdsError < EvaluationError; end
      # Raised when filter_condition parameter is invalid
      class InvalidFilterConditionError < EvaluationError; end

      # ============================================================================
      # PERFORMANCE CONSTANTS
      # ============================================================================
      # Default limit for result sets to prevent memory issues
      # Set to 1M to handle large datasets while maintaining performance
      DEFAULT_LIMIT = 1_000_000
      # Batch size for processing objects in chunks to manage memory usage
      BATCH_SIZE = 100

      # Subflow parent types for performance optimization
      SUBFLOW_PARENT_TYPES = %w[subflow input output].freeze

      # ============================================================================
      # ABSTRACT METHODS (Must be implemented by subclasses)
      # ============================================================================

      # Default implementation for extracting values from filtered objects
      # This method provides a default implementation that can be overridden by subclasses
      # for custom behavior. It automatically chooses between blueprint rendering and
      # simple attribute extraction based on the evaluator configuration.
      #
      # @param filtered_objects [Array] The filtered objects to extract values from
      # @param projection_strategy [Symbol, String] The projection strategy to use
      #   - :full - Extract all available data
      #   - :minimal - Extract only essential data
      #   - :custom - Custom extraction strategy
      # @return [Array] Array of extracted values
      def get_values(filtered_objects, projection_strategy = :full)
        Rails.logger.info "[OBJECT_EVALUATOR_BASE] getting values for filtered_objects: #{filtered_objects.inspect} and projection_strategy: #{projection_strategy}"
        return [] if filtered_objects.blank?
        # Use asset-specific rendering if configured
        if respond_to?(:use_asset_rendering?) && use_asset_rendering?
          response = common_get_asset_values(filtered_objects, projection_strategy)
        # Use blueprint rendering if configured, otherwise use simple attribute extraction
        elsif use_blueprint_rendering?
          response = common_get_blueprint_values(filtered_objects, blueprint_class, projection_strategy, full_view_name)
        else
          response = common_get_simple_values(filtered_objects, simple_attributes)
        end
        Rails.logger.info "[OBJECT_EVALUATOR_BASE] response: #{response}"
        return json_response? ? response.as_json : response
      rescue NotImplementedError
        # If configuration methods are not implemented, fall back to abstract method
        raise NotImplementedError, 'get_values must be implemented by subclass or configure blueprint_class/simple_attributes'
      end

      # ============================================================================
      # PUBLIC METHODS
      # ============================================================================

      # Default implementation for fetching objects
      # This method provides a default implementation that can be overridden by subclasses
      # for custom behavior. It automatically chooses the appropriate fetch strategy
      # based on the evaluator configuration.
      #
      # @param object_ids [Array<Integer>, nil] Array of object IDs to fetch
      # @return [ActiveRecord::Relation, Array] The fetched objects
      def fetch_objects(object_ids)
        Rails.logger.info "[OBJECT_EVALUATOR_BASE] fetching objects for object_ids: #{object_ids}"
        return [] if use_custom_fetch?
        case fetch_strategy
        when :account
          scope = common_fetch_account_objects(object_ids, account_method)
        when :scoper
          scope = common_fetch_scoper_objects(object_ids, scoper_method)
        when :model
          scope = common_fetch_objects(object_ids, base_scope)
        when :user
          scope = common_fetch_user_objects(object_ids)
        else
          raise NotImplementedError, "Unknown fetch strategy: #{fetch_strategy}"
        end
        # Apply includes if specified
        scope = scope.includes(fetch_includes) if fetch_includes.any?
        Rails.logger.info "[OBJECT_EVALUATOR_BASE] fetched objects: #{scope.inspect}"
        scope
      rescue NotImplementedError
        # If configuration methods are not implemented, fall back to abstract method
        raise NotImplementedError, 'fetch_objects must be implemented by subclass or configure fetch_strategy'
      end

      # Main evaluation method that orchestrates the entire evaluation process
      # This method coordinates filtering, sorting, and value extraction to produce
      # the final results based on the provided parameters.
      #
      # @param object_ids [Array<Integer>, nil] Array of object IDs to evaluate
      # @param filter_condition [Hash, Array] The filter conditions to apply
      # @param sort_order [Hash] The sort order configuration
      #   - :sort_by [String] Field to sort by (created_at, updated_at, bo_created_at, bo_updated_at)
      #   - :order_by [String] Sort direction (asc, desc)
      # @param projection_strategy [Symbol, String] The projection strategy to use
      # @return [Array] Array of final evaluated values
      # @raise [EvaluationError] If evaluation fails
      def evaluate(object_ids, filter_condition, sort_order, projection_strategy = :full)
        Rails.logger.info "[OBJECT_EVALUATOR_BASE] evaluating for object_ids: #{object_ids} and filter_condition: #{filter_condition} and sort_order: #{sort_order} and evaluate_on: #{evaluate_on.inspect} and projection_strategy: #{projection_strategy}"
        validate_inputs!(object_ids, filter_condition, sort_order)
        validate_projection_strategy!(projection_strategy)
        filtered_objects = filter_objects(object_ids, filter_condition, sort_order)
        Rails.logger.info "[OBJECT_EVALUATOR_BASE] filtered_objects: #{filtered_objects.inspect}"
        get_values(filtered_objects, projection_strategy)
      rescue StandardError => e
        Rails.logger.error "Evaluation failed: #{e.message}"
        Rails.logger.error e.backtrace.join("\n")
        raise EvaluationError, "Invalid Configuration"
      end

      private

      # ============================================================================
      # PRIVATE METHODS
      # ============================================================================

      # Validates all input parameters for the evaluation process
      # This method ensures that all required parameters are present and valid
      # before proceeding with the evaluation.
      #
      # @param object_ids [Array<Integer>, nil] Array of object IDs to validate
      # @param filter_condition [Hash, Array] The filter condition to validate
      # @param sort_order [Hash] The sort order configuration to validate
      # @raise [EvaluationError] If any validation fails
      def validate_inputs!(object_ids, filter_condition, sort_order)
        Rails.logger.info "[OBJECT_EVALUATOR_BASE] validating inputs for object_ids: #{object_ids} and filter_condition: #{filter_condition} and sort_order: #{sort_order}"
        validate_object_ids!(object_ids)
        validate_filter_condition!(filter_condition)
        validate_sort_order!(sort_order)
      end

      # Validates the projection strategy parameter
      # Ensures that the specified projection strategy is valid and supported
      #
      # @param projection_strategy [Symbol, String] The projection strategy to validate
      # @raise [EvaluationError] If projection strategy is invalid
      def validate_projection_strategy!(projection_strategy)
        Rails.logger.info "[OBJECT_EVALUATOR_BASE] validating projection strategy for projection_strategy: #{projection_strategy}"
        return if projection_strategy.nil? || valid_projection_strategy?(projection_strategy)
        raise EvaluationError, "Invalid Configuration"
      end

      # Validates the object_ids parameter
      # Ensures that object_ids is either nil or a valid array
      #
      # @param object_ids [Array<Integer>, nil] Array of object IDs to validate
      # @raise [InvalidObjectIdsError] If object_ids is invalid
      def validate_object_ids!(object_ids)
        Rails.logger.info "[OBJECT_EVALUATOR_BASE] validating object_ids for object_ids: #{object_ids}"
        return if object_ids.nil? || object_ids.is_a?(Array)
        raise InvalidObjectIdsError, "object_ids must be nil or an Array, got #{object_ids.class}"
      end

      # Validates the evaluate_on parameter
      # Ensures that the evaluation context is present and valid
      #
      # @raise [EvaluationError] If evaluate_on is nil or empty
      def validate_evaluate_on!
        Rails.logger.info "[OBJECT_EVALUATOR_BASE] validating evaluate_on for evaluate_on: #{evaluate_on}"
        return if evaluate_on.present?
        raise EvaluationError, "Invalid Configuration"
      end

      # Validates the filter_condition parameter
      # Ensures that the filter condition is either nil, a Hash, or an Array
      #
      # @param filter_condition [Hash, Array] The filter condition to validate
      # @raise [InvalidFilterConditionError] If filter_condition is invalid
      def validate_filter_condition!(filter_condition)
        Rails.logger.info "[OBJECT_EVALUATOR_BASE] validating filter_condition for filter_condition: #{filter_condition}"
        return if filter_condition.nil? || filter_condition.is_a?(Hash) || filter_condition.is_a?(Array)
        raise InvalidFilterConditionError, "filter_condition must be nil, Hash, or Array, got #{filter_condition.class}"
      end

      # Validates the sort_order parameter
      # Ensures that the sort order configuration is either nil or a valid Hash
      #
      # @param sort_order [Hash] The sort order configuration to validate
      # @raise [EvaluationError] If sort_order is invalid
      def validate_sort_order!(sort_order)
        Rails.logger.info "[OBJECT_EVALUATOR_BASE] validating sort_order for sort_order: #{sort_order}"
        return if sort_order.nil? || sort_order.is_a?(Hash)
        raise EvaluationError, "Invalid Configuration"
      end

      # ============================================================================
      # SORTING METHODS
      # ============================================================================

      # ============================================================================
      # HELPER METHODS
      # ============================================================================

      # Evaluates custom evaluation context based on node configuration
      # This method determines the appropriate evaluation context based on
      # the node's parent_value and handles various field types.
      #
      # @param evaluate_on [Object] The base evaluation context
      # @param node [Hash] The node configuration containing parent_value and other data
      # @return [Object] The appropriate evaluation context
      def evaluate_on_custom_eval(evaluate_on, node)
        entity = evaluate_on
        task_evalution = entity.is_a?(Itil::ItTask)
        evaluate_on = evaluate_on.taskable if task_evalution
        case node[:parent_value].to_sym
        when :requester_fields
          entity = evaluate_on.requester
        when :service_request_fields
          if node.key?(:item_id)
            entity = evaluate_on.requested_catalog_items.includes(:item).find_by(item_id: node[:item_id])
          else
            entity = ((node[:value].to_sym != :requested_for) ? evaluate_on.requested_catalog_items.first : evaluate_on)
          end
        when :requested_for_fields
          entity = evaluate_on.requested_for_user
        end
        entity
      end

      # ============================================================================
      # FILTERING METHODS
      # ============================================================================

      # Filters objects based on the provided conditions and evaluation context
      # This method processes filter conditions and applies appropriate filtering
      # logic based on the condition type and evaluation context.
      #
      # @param object_ids [Array<Integer>, nil] Array of object IDs to filter
      # @param filter_condition [Hash, Array] The filter conditions to apply
      # @param sort_order [Hash] The sort order configuration
      # @return [Array] Array of filtered and sorted objects
      def filter_objects(object_ids, filter_condition, sort_order)
        Rails.logger.info "[OBJECT_EVALUATOR_BASE] filtering objects -- filter_condition: #{filter_condition} and sort_order: #{sort_order}"
        return [] if filter_condition.blank?
        filtered_objects = process_filter_conditions(filter_condition, object_ids)
        Rails.logger.info "[OBJECT_EVALUATOR_BASE] filtered_items - #{filtered_objects}"
        apply_sorting(filtered_objects, sort_order, DEFAULT_LIMIT)
      end

      def process_filter_conditions(filter_condition, object_ids)
        filtered_objects = []
        current_evaluate_on = evaluate_on
        filter_condition.each do |condition|
          condition = condition.with_indifferent_access
          parent_value_sym = condition[:parent_value]&.to_sym
          current_evaluate_on = evaluate_on_custom_eval(current_evaluate_on, condition) if parent_value_sym.present?
          process_condition_by_type(condition, parent_value_sym, current_evaluate_on, object_ids, filtered_objects)
        end
        filtered_objects
      end

      def process_condition_by_type(condition, parent_value_sym, current_evaluate_on, object_ids, filtered_objects)
        case parent_value_sym
        when :service_request_fields
          process_service_request_condition(condition, current_evaluate_on, filtered_objects)
        when :requester_fields, :requested_for_fields
          filtered_objects.concat(handle_requester_fields(condition, current_evaluate_on))
        when :ticket_fields, :problem_fields, :change_fields, :release_fields, :task_fields
          filtered_objects.concat(handle_module_fields(condition, current_evaluate_on, object_ids))
        end
        process_special_condition_types(condition, original_evaluate_on || current_evaluate_on, object_ids, filtered_objects)
        process_direct_record_condition(condition, filtered_objects)
      end

      def process_service_request_condition(condition, current_evaluate_on, filtered_objects)
        if condition[:value].to_sym == :requested_for && evaluate_object_type == 'requesters'
          filtered_objects << current_evaluate_on.safe_send(:requested_for_user)
        else
          filtered_objects.concat(handle_service_request_fields(condition, current_evaluate_on))
        end
      end

      def process_special_condition_types(condition, current_evaluate_on, object_ids, filtered_objects)
        filtered_objects.concat(handle_reader_fields(condition, current_evaluate_on, object_ids)) if condition[:parent_type] == 'reader'
        return unless SUBFLOW_PARENT_TYPES.include?(condition[:parent_type])
        filtered_objects.concat(handle_subflow_fields(condition, current_evaluate_on, object_ids))
      end

      def process_direct_record_condition(condition, filtered_objects)
        return if condition[:parent_value].present?
        if condition[:evaluate_on].present?
          filtered_objects.concat(fetch_objects(Array(condition[:value]).map(&:to_i), condition[:evaluate_on]))
        else
          filtered_objects.concat(fetch_objects(Array(condition[:value]).map(&:to_i)))
        end
      end

      # ============================================================================
      # FIELD HANDLER METHODS
      # ============================================================================

      # Safely calls a method on the evaluation object, handling NoMethodError gracefully
      # @param evaluate_on [Object] The evaluation context
      # @param method_name [Symbol] The method name to call
      # @return [Object, nil] The result of the method call or nil if method doesn't exist
      def safe_method_call(evaluate_on, method_name)
        if evaluate_on.respond_to?(method_name)
          # Set thread-local flag to indicate we're in object evaluator context
          # This allows methods like wf_department_head and wf_reporting_manager
          # to return objects instead of IDs when called from object evaluator
          Thread.current[:object_evaluator_context] = true
          begin
            evaluate_on.safe_send(method_name)
          ensure
            Thread.current[:object_evaluator_context] = false
          end
        else
          Rails.logger.warn "[OBJECT_EVALUATOR_BASE] Method #{method_name} not found on #{evaluate_on.class.name}"
          nil
        end
      rescue => e
        Rails.logger.error "[OBJECT_EVALUATOR_BASE] Error calling method #{method_name} on #{evaluate_on.class.name}: #{e.message}"
        nil
      ensure
        Thread.current[:object_evaluator_context] = false
      end

      # Handles filtering for service request fields
      # Processes service request specific fields and returns filtered objects
      # based on the field configuration and evaluation context.
      #
      # @param condition [Hash] The filter condition containing field information
      # @param evaluate_on [Object] The evaluation context
      # @return [Array] Array of filtered objects
      # @raise [EvaluationError] If field type validation fails
      def handle_service_request_fields(condition, evaluate_on)
        Rails.logger.info "[OBJECT_EVALUATOR_BASE] handling service request fields for condition: #{condition} and evaluate_on: #{evaluate_on}"
        flat_field = find_service_request_field(condition, evaluate_on)
        return [] if flat_field.blank?
        lookup_obj_ids = extract_lookup_object_ids(flat_field, condition, evaluate_on)
        filtered_objects = fetch_objects_for_service_request_field(flat_field, lookup_obj_ids, condition)
        Rails.logger.info "[OBJECT_EVALUATOR_BASE] filtered_objects: #{filtered_objects}"
        filtered_objects
      end

      def find_service_request_field(condition, evaluate_on)
        condition_value_str = condition[:value].to_s
        evaluate_on.item.flat_fields.find do |field|
          (field.multi_lookup_field? || field.lookup_field?) &&
          !field.archived? &&
          field.name.to_s == condition_value_str
        end
      end

      def extract_lookup_object_ids(flat_field, condition, evaluate_on)
        if flat_field.multi_lookup_field?
          evaluate_on.multi_select_value&.multi_dropdown_data&.dig(flat_field.column_name)
        else
          Array(evaluate_on.lookup_field_values.dig(condition[:value].to_s, :id))
        end
      end

      def fetch_objects_for_service_request_field(flat_field, lookup_obj_ids, condition)
        if flat_field.bo_lookup?
          fetch_objects(Array(lookup_obj_ids), flat_field.bo_id)
        else
          validate_and_fetch_standard_objects(flat_field, lookup_obj_ids, condition)
        end
      end

      def validate_and_fetch_standard_objects(flat_field, lookup_obj_ids, condition)
        datasource = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[flat_field.data_source]
        raise EvaluationError, "#{datasource.to_s.pluralize}" if handle_requester_all_users_field(datasource.to_s.pluralize) != handle_requester_all_users_field(evaluate_object_type.pluralize)
        fetch_objects(Array(lookup_obj_ids))
      end

      # Handles filtering for requester and requested_for fields
      # Processes requester-related fields and validates object types
      # before returning filtered objects.
      #
      # @param condition [Hash] The filter condition containing field information
      # @param evaluate_on [Object] The evaluation context
      # @return [Array] Array of filtered objects
      # @raise [EvaluationError] If object type validation fails
      def handle_requester_fields(condition, evaluate_on)
        Rails.logger.info "[OBJECT_EVALUATOR_BASE] handling requester fields for condition: #{condition} and evaluate_on: #{evaluate_on}"
        filtered_objects = []
        # Memoize value conversion
        condition_value = condition[:value]
        condition_value = "" if %w[email name].include?(condition_value)
        key = condition_value.to_sym
        if key.present?
          converted_key = key.to_s.sub(/_id$/, "").to_sym
          filtered_object = safe_method_call(evaluate_on, converted_key)
        else
          filtered_object = evaluate_on
        end
        return filtered_objects if filtered_object.blank?
        # Validate object type
        validate_object_type(filtered_object, condition)
        filtered_objects << filtered_object
        Rails.logger.info "[OBJECT_EVALUATOR_BASE] filtered_objects: #{filtered_objects}"
        filtered_objects
      end

      # Handles filtering for module fields (tickets, problems, changes, releases)
      # Processes module-specific fields and handles both direct object references
      # and custom field lookups.
      #
      # @param condition [Hash] The filter condition containing field information
      # @param evaluate_on [Object] The evaluation context
      # @return [Array] Array of filtered objects
      # @raise [EvaluationError] If field type validation fails
      def handle_module_fields(condition, evaluate_on, object_ids)
        Rails.logger.info "[OBJECT_EVALUATOR_BASE] handling module fields for condition: #{condition} and evaluate_on: #{evaluate_on}"
        filtered_object = find_direct_field_object(condition, evaluate_on)
        if filtered_object.present?
          handle_direct_field_object(filtered_object, condition)
        else
          handle_lookup_field_validation(condition, evaluate_on)
        end
      end

      def find_direct_field_object(condition, evaluate_on)
        condition_value = condition[:value]
        key = condition_value.to_sym
        converted_key = key.to_s.sub(/_id$/, "").to_sym
        safe_method_call(evaluate_on, converted_key)
      end

      def handle_direct_field_object(filtered_object, condition)
        Rails.logger.info "[OBJECT_EVALUATOR_BASE] Direct field validation"
        validate_object_type(filtered_object, condition)
        [filtered_object]
      end

      def handle_lookup_field_validation(condition, evaluate_on)
        Rails.logger.info "[OBJECT_EVALUATOR_BASE] Lookup field validation"
        module_field = find_module_field(condition, evaluate_on)
        return [] if module_field.blank?
        module_field_type = module_field.data_source_label
        return [] if module_field_type.blank?
        process_module_field_by_type(module_field, module_field_type, condition, evaluate_on)
      end

      def find_module_field(condition, evaluate_on)
        parent_value_sym = condition[:parent_value].to_sym
        condition_value_str = condition[:value].to_s
        module_fields = get_module_fields(parent_value_sym, evaluate_on)
        module_fields.find { |field| field.name.to_s == condition_value_str }
      end

      def get_module_fields(parent_value_sym, evaluate_on)
        if parent_value_sym.eql?(:ticket_fields)
          evaluate_on.workspace.active_ticket_fields_from_cache
        elsif parent_value_sym.eql?(:task_fields)
          evaluate_on.account.task_fields_from_cache(determine_evaluate_type(evaluate_on.taskable))
        else
          evaluate_on.workspace.safe_send("#{parent_value_sym}_from_cache")
        end
      end

      def process_module_field_by_type(module_field, module_field_type, condition, evaluate_on)
        if module_field_type.starts_with?("bo_")
          handle_custom_object_field(module_field, condition, evaluate_on)
        else
          handle_standard_field(module_field, module_field_type, condition, evaluate_on)
        end
      end

      def handle_custom_object_field(module_field, condition, evaluate_on)
        lego_id = module_field.field_options["bo_id"] || module_field.field_options[:bo_id]
        lookup_values = lookup_values(condition[:parent_value].to_sym, module_field, evaluate_on)
        if lookup_values.is_a?(Array)
          fetch_objects(Array(lookup_values), lego_id)
        else
          fetch_records_using_identity_field_values(lego_id, Array(lookup_values))
        end
      end

      def handle_standard_field(module_field, module_field_type, condition, evaluate_on)
        validate_field_type_match(module_field_type, condition)
        lookup_values = lookup_values(condition[:parent_value].to_sym, module_field, evaluate_on)
        fetch_objects(Array(lookup_values))
      end

      def validate_field_type_match(module_field_type, condition)
        return if handle_requester_all_users_field(evaluate_object_type) == handle_requester_all_users_field(module_field_type)
        raise EvaluationError, "#{module_field_type.to_s}"
      end

      def handle_requester_all_users_field(module_field_type)
        (module_field_type.to_s == 'all_users') ? 'requesters' : module_field_type
      end

      def validate_object_type(filtered_object, condition)
        return if filtered_object.class.name.to_s == evaluate_model_name.to_s
        raise EvaluationError, "#{evaluate_model_name.to_s}"
      end

      def lookup_values(parent_value_sym, module_field, evaluate_on)
        lookup_data = parent_value_sym.eql?(:ticket_fields) ? evaluate_on.active_custom_fields_values(:id)[module_field[:name].to_s] : evaluate_on.custom_field_values(:id)[module_field[:name].to_s]
        return [] if lookup_data.blank?
        if lookup_data.is_a?(Array)
          lookup_data.map do |item|
            item.is_a?(Hash) ? item[:id].to_i : item.to_i
          end
        else
          lookup_data = lookup_data.is_a?(Hash) ? lookup_data[:id].to_i : lookup_data.to_i
          Array(lookup_data).map(&:to_i)
        end
      end

      # Handles filtering for reader fields
      # Processes reader node context and extracts object information
      # based on the reader configuration and node data.
      #
      # @param condition [Hash] The filter condition containing field information
      # @param evaluate_on [Object] The evaluation context
      # @param object_ids [Array<Integer>] Array of object IDs
      # @return [Array] Array of filtered objects
      # @raise [EvaluationError] If object type validation fails
      def handle_reader_fields(condition, evaluate_on, object_ids)
        Rails.logger.info "[OBJECT_EVALUATOR_BASE] handling reader fields for condition: #{condition} and evaluate_on: #{evaluate_on} and object_ids: #{object_ids}"
        node_value = retrieve_reader_node_value(condition, evaluate_on)
        return [] if node_value.blank? || !node_value["bo_records"]
        condition_value_str = normalize_condition_value(condition[:value].to_s)
        object_type = determine_object_type(node_value, condition_value_str)
        validate_reader_object_type(object_type, condition, condition_value_str)
        fetch_reader_objects(node_value, condition_value_str, condition)
      end

      def retrieve_reader_node_value(condition, evaluate_on)
        data = retrieve_node_context(evaluate_on)
        parent_node_id = condition[:parent_node_id].to_s
        data[parent_node_id]
      end

      def normalize_condition_value(condition_value_str)
        %w[bo_display_id display_id].include?(condition_value_str) ? "" : condition_value_str
      end

      def determine_object_type(node_value, condition_value_str)
        object_type_key = condition_value_str.present? ? "#{condition_value_str}_data_source_type" : "bo_data_source_type"
        Itil::BusinessObject::BoConstants::LOOKUP_NAME_BY_ID[node_value[object_type_key]]
      end

      def validate_reader_object_type(object_type, condition, condition_value_str)
        return if object_type.to_s.pluralize == evaluate_object_type.pluralize
        raise EvaluationError, "#{object_type.to_s.pluralize}"
      end

      def fetch_reader_objects(node_value, condition_value_str, condition)
        object_type_key = condition_value_str.present? ? "#{condition_value_str}_data_source_type" : "bo_data_source_type"
        if custom_object_type?(node_value, object_type_key)
          fetch_custom_reader_objects(node_value, condition_value_str, condition)
        else
          fetch_standard_reader_objects(node_value, condition_value_str)
        end
      end

      def custom_object_type?(node_value, object_type_key)
        node_value[object_type_key].eql?(Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:custom_object])
      end

      def fetch_custom_reader_objects(node_value, condition_value_str, condition)
        bo_id_field = condition_value_str.present? ? "#{condition_value_str}_data_source" : "bo_data_source"
        bo_id = node_value[bo_id_field]
        validate_custom_object_match(bo_id, condition)
        bo_id_record = condition_value_str.presence || "bo_display_id"
        bo_record_id = node_value[bo_id_record]
        fetch_objects(Array(bo_record_id), bo_id)
      end

      def validate_custom_object_match(bo_id, condition)
        return if bo_id.to_s == condition[:evaluate_on].to_s
        bo = Itil::BusinessObject.find_by(id: bo_id)
        raise EvaluationError, "Invalid custom object resolved: #{bo&.title}"
      end

      def fetch_standard_reader_objects(node_value, condition_value_str)
        object_key = condition_value_str.present? ? node_value[condition_value_str] : node_value["id"]
        fetch_objects(Array(object_key))
      end

      def handle_subflow_fields(condition, evaluate_on, object_ids)
        Rails.logger.info "[OBJECT_EVALUATOR_BASE] handling subflow fields for condition: #{condition} and evaluate_on: #{evaluate_on} and object_ids: #{object_ids}"
        # Retrieve the subflow node context
        data = retrieve_node_context(evaluate_on)
        parent_node_id = condition[:parent_node_id].to_s
        resolved_value = data.dig(parent_node_id, condition[:value])&.with_indifferent_access
        return [] if resolved_value.blank?
        if resolved_value[:bo_display_id].present?
          fetch_objects(Array(resolved_value[:bo_display_id]), resolved_value[:bo_data_source])
        else
          fetch_objects(Array(resolved_value[:id]))
        end
      end
    end
  end
end
