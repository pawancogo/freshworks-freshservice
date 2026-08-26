# frozen_string_literal: true

# Field Evaluator Base Class
#
# This is the base class for all field evaluators used by the workflow engine.
# It provides a framework for evaluating, filtering, and extracting values from
# various field types including custom dropdowns, multi-select fields, nested fields,
# and lookup fields. The class is designed to handle field evaluation efficiently
# with optimized filtering and value extraction.
#
# Key Features:
# - Abstract base class for field evaluation
# - Support for multiple field types (custom dropdowns, multi-select, nested fields, etc.)
# - Efficient filtering and value extraction
# - Comprehensive validation and error handling
# - Flexible field option handling with caching
# - Support for picklist and shared picklist values
#
# Usage:
#   class MyFieldEvaluator < Va::Evaluators::FieldEvaluatorBase
#     def field_collection_name
#       'my_fields'
#     end
#
#     def get_field_options(field, account, workspace)
#       # Implementation for field-specific options
#     end
#
#     def default_entity_type
#       'my_entity'
#     end
#   end
#
#   evaluator = MyFieldEvaluator.new(nil, nil, evaluate_on, nil, nil)
#   results = evaluator.evaluate(field_names, filter_conditions, sort_order)
#
# @author Arun
module Va
  module Evaluators
    class FieldEvaluatorBase
      include Workflow::RangeQueryHelper
      include Itil::BusinessObject::Helpers
      include Workflow::Evaluators::Helpers
      include Va::Util
      include Va::Evaluators::EvaluatorContextMixin

      # ============================================================================
      # FIELD TYPE CONSTANTS
      # ============================================================================
      CUSTOM_DROPDOWN = "custom_dropdown"
      CUSTOM_MULTI_SELECT_DROPDOWN = "custom_multi_select_dropdown"
      NESTED_FIELD = "nested_field"
      CUSTOM_MULTI_LOOKUP = "custom_multi_lookup"
      CUSTOM_LOOKUP = "custom_lookup"
      CUSTOM_LOOKUP_BIGINT = "custom_lookup_bigint"

      # ============================================================================
      # DEFAULT FIELD CONSTANTS
      # ============================================================================
      DEFAULT_STATUS = "default_status"
      DEFAULT_SOURCE = "default_source"
      DEFAULT_PRIORITY = "default_priority"
      DEFAULT_IMPACT = "default_impact"
      DEFAULT_CATEGORY = "default_category"
      DEFAULT_DEPARTMENT = "default_department"
      DEFAULT_GROUP = "default_group"

      # ============================================================================
      # CHANGE-SPECIFIC CONSTANTS
      # ============================================================================
      DEFAULT_RISK = "default_risk"
      DEFAULT_CHANGE_TYPE = "default_change_type"

      # ============================================================================
      # TICKET-SPECIFIC CONSTANTS
      # ============================================================================
      DEFAULT_URGENCY = "default_urgency"
      DEFAULT_TICKET_TYPE = "default_ticket_type"

      # ============================================================================
      # COMMON UTILITY CONSTANTS
      # ============================================================================
      VALUE_KEY = "value"
      ID_KEY = "id"
      DISPLAY_ID_KEY = "display_id"
      AGENT_CHOICES = "agent_choices"

      # ============================================================================
      # FIELD TYPE CATEGORIES
      # ============================================================================
      PICKLIST_FIELD_TYPES = [CUSTOM_DROPDOWN, CUSTOM_MULTI_SELECT_DROPDOWN].freeze

      # Field types that use shared picklist values
      NESTED_FIELD_TYPES = [NESTED_FIELD, DEFAULT_CATEGORY].freeze

      # ============================================================================
      # PERFORMANCE CONSTANTS
      # ============================================================================
      FIELD_CACHE_TTL = 5.minutes
      MAX_FIELD_OPTIONS = 10_000
      BATCH_SIZE = 100

      # ============================================================================
      # ERROR CLASSES
      # ============================================================================
      class EvaluationError < StandardError; end
      class InvalidFieldIdsError < EvaluationError; end
      class InvalidFilterConditionError < EvaluationError; end

      # ============================================================================
      # PUBLIC METHODS
      # ============================================================================

      # Generic implementation for fetching field fields
      # @param field_names [Array<String>] Array of field names
      # @return [Array] Array of field options
      def fetch_fields(field_names, filter_condition = nil)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] fetching fields for field_names: #{field_names} and filter_condition: #{filter_condition}"
        return [] if field_names.blank?
        account = Account.current
        workspace = Workspace.current
        scoper = get_current_scoper
        Rails.logger.info "[FIELD_EVALUATOR_BASE] scoper: #{scoper}"
        cached_fields = scoper.send("#{field_collection_name}_fields")
        Rails.logger.info "[FIELD_EVALUATOR_BASE] cached_fields: #{cached_fields}"
        return [] unless cached_fields
        fields_by_name = cached_fields.index_by(&:name)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] fields_by_name: #{fields_by_name}"
        field_names.filter_map do |field_name|
          field = fields_by_name[field_name]
          next unless field
          [field, get_field_options(field, account, workspace)]
        end
      end

      # Default implementation for filtering fields - can be overridden by subclasses
      # @param fields [Array] The fields to filter
      # @param filter_conditions [Array] The filter conditions
      # @param sort_order [Hash] The sort order configuration
      # @return [Array] Filtered fields
      def filter_fields(fields, filter_conditions, sort_order)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] filtering fields for fields: #{fields} and filter_conditions: #{filter_conditions} and sort_order: #{sort_order}"
        return [] if fields.blank? || filter_conditions.blank?
        # Process all fields and include them even if they return empty arrays
        fields.filter_map do |field|
          next if field.blank? || field[0].blank?
          Rails.logger.info "[FIELD_EVALUATOR_BASE] filtering field: #{field}"
          filtered_data = filter_single_field(field, filter_conditions, sort_order)
          Rails.logger.info "[FIELD_EVALUATOR_BASE] filtered_data: #{filtered_data}"
          [field[0], filtered_data] if filtered_data.present?
        end
      end

      # Default implementation for extracting values - can be overridden by subclasses
      # @param filtered_fields [Array] The filtered fields
      # @return [Array] Array of extracted values
      def get_values(filtered_fields)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] getting values for filtered_fields: #{filtered_fields}"
        return [] if filtered_fields.blank?
        filtered_fields.filter_map do |filtered_field|
          extract_field_values(filtered_field) if filtered_field.present?
        end
      end

      # Orchestrates the evaluation by fetching, filtering, and extracting values.
      # This is the main entry point for field evaluation and coordinates the entire
      # process from field fetching to final value extraction.
      #
      # @param field_names [Array<String>] Array of field names to evaluate
      # @param filter_condition [Hash, Array] The filter conditions to apply
      # @param sort_order [Hash] The sort order configuration
      #   - :sort_by [String] Field to sort by
      #   - :order_by [String] Sort direction (asc, desc)
      # @param projection_strategy [Symbol, String] The projection strategy to use
      #   - :full - Extract all available data (default)
      #   - :minimal - Extract only essential data
      #   - :custom - Custom extraction strategy
      # @return [Array] Array of final evaluated values
      # @raise [EvaluationError] If evaluation fails
      def evaluate(field_names, filter_condition, sort_order, projection_strategy = :full)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] evaluating field_names: #{field_names} and filter_condition: #{filter_condition} and sort_order: #{sort_order} and projection_strategy: #{projection_strategy}"
        validate_field_inputs!(field_names, filter_condition, sort_order)
        fields = fetch_fields(field_names, filter_condition)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] fields: #{fields}"
        return [] if fields.blank?
        filtered_fields = filter_fields(fields, filter_condition, sort_order)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] filtered_fields: #{filtered_fields}"
        return [] if filtered_fields.blank?
        get_values(filtered_fields)
      rescue StandardError => e
        Rails.logger.error "Field evaluation failed: #{e.message}"
        Rails.logger.error e.backtrace.join("\n")
        raise EvaluationError, "Invalid Configuration"
      end

      # ============================================================================
      # PROTECTED METHODS
      # ============================================================================

      protected

      # Abstract method - subclasses must implement to specify field collection name
      # This method defines which field collection the evaluator should work with.
      # For example, ticket fields, service request fields, etc.
      #
      # @return [String] The field collection name (e.g., 'ticket_fields', 'service_request_fields')
      # @raise [NotImplementedError] If not implemented by subclass
      def field_collection_name
        raise NotImplementedError, 'field_collection_name must be implemented by subclass'
      end

      # Abstract method - subclasses must implement to handle field-specific options
      # This method defines how field options are retrieved for different field types.
      # It should handle the specific logic for extracting options from various field types.
      #
      # @param field [Object] The field object to get options for
      # @param account [Account] The current account context
      # @param workspace [Workspace] The current workspace context
      # @return [Array] Array of field options in the format [[id, value], ...]
      # @raise [NotImplementedError] If not implemented by subclass
      def get_field_options(field, account, workspace)
        raise NotImplementedError, 'get_field_options must be implemented by subclass'
      end

      # Common field options implementation
      # @param field_type [String] The field type
      # @param field [Object] The field object
      # @param account [Account] The current account
      # @param workspace [Workspace] The current workspace
      # @param entity_type [String] The entity type
      # @return [Array] Array of field options
      def get_common_field_options(field_type, field, account, workspace = nil, entity_type = nil)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] getting common field options for field_type: #{field_type} and field: #{field} and account: #{account} and workspace: #{workspace} and entity_type: #{entity_type}"
        # Handle picklist field types
        return get_picklist_values(field) if PICKLIST_FIELD_TYPES.include?(field_type)
        # Handle nested field types
        return get_shared_picklist_values_collect(field, entity_type) if NESTED_FIELD_TYPES.include?(field_type)
        # Handle common field types using hash-based dispatch
        field_option_handlers[field_type]&.call(field, account, workspace, entity_type) || []
      end

      # Hash-based field option handlers to reduce cyclomatic complexity
      # @return [Hash] Hash mapping field types to their handler methods
      def field_option_handlers
        @field_option_handlers ||= {
          DEFAULT_SOURCE => ->(_field, account, _workspace, _entity_type) { get_source_options(account) },
          DEFAULT_STATUS => ->(_field, account, _workspace, entity_type) { get_status_options(account, entity_type || default_entity_type, entity_type) },
          DEFAULT_DEPARTMENT => ->(_field, account, _workspace, _entity_type) { get_department_options(account) },
          DEFAULT_GROUP => ->(_field, account, _workspace, _entity_type) { get_group_options(account) },
          DEFAULT_PRIORITY => ->(_field, account, _workspace, entity_type) { get_priority_options(account, entity_type) },
          DEFAULT_IMPACT => ->(_field, account, _workspace, entity_type) { get_impact_options(account, entity_type) },
          CUSTOM_LOOKUP => ->(field, account, workspace, _entity_type) { get_custom_lookup_options(field, account, workspace) },
          CUSTOM_LOOKUP_BIGINT => ->(field, account, workspace, _entity_type) { get_custom_lookup_options(field, account, workspace) },
          CUSTOM_MULTI_LOOKUP => ->(field, account, workspace, _entity_type) { get_custom_lookup_options(field, account, workspace) }
        }
      end

      # Abstract method - subclasses must implement to specify default entity type
      # This method defines the default entity type for the evaluator, which is used
      # when determining field options and validation logic.
      #
      # @return [String] The default entity type (e.g., 'ticket', 'change', 'problem', 'release')
      # @raise [NotImplementedError] If not implemented by subclass
      def default_entity_type
        raise NotImplementedError, 'default_entity_type must be implemented by subclass'
      end

      # Gets the current scoper (workspace or account)
      # @return [Workspace, Account] The current scoper
      def get_current_scoper
        workspace = Workspace.current
        account = Account.current
        return account if workspace.blank?
        workspace.global_workspace? ? account : workspace
      end

      # Gets picklist values for a field (optimized implementation)
      # Uses pluck for better performance by only fetching required columns from database
      # @param field [Object] The field object
      # @return [Array] Array of picklist values as [id, value] pairs
      def get_picklist_values(field)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] getting picklist values for field: #{field}"
        return [] unless field.respond_to?(:picklist_values)
        picklist_values = field.picklist_values
        return [] if picklist_values.nil?
        Rails.logger.info "[FIELD_EVALUATOR_BASE] picklist_values: #{picklist_values}"
        # Use pluck for optimal performance - only fetches value and id columns from database
        (field.field_type == CUSTOM_MULTI_SELECT_DROPDOWN) ? picklist_values.pluck(VALUE_KEY.to_sym, DISPLAY_ID_KEY.to_sym) : picklist_values.pluck(DISPLAY_ID_KEY.to_sym, VALUE_KEY.to_sym)
      end

      def get_shared_picklist_values_collect(field, mod)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] getting shared picklist values for field: #{field} and mod: #{mod}"
        if field.respond_to?(:category_field?) && field.category_field?
          category_value_from_cache = Account.current.shared_picklist_value_from_cache
        else
          category_value_from_cache = field.safe_send("#{mod}_picklist_value_from_cache")
        end
        Rails.logger.info "[FIELD_EVALUATOR_BASE] category_value_from_cache: #{category_value_from_cache}"
        flatten_nested_data(category_value_from_cache)
      end

      # Gets source options for an account
      # @param account [Account] The account
      # @return [Array] Array of source options
      def get_source_options(account = nil)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] getting source options for account: #{account}"
        account ||= Account.current
        return [] unless account.respond_to?(:translated_ticket_sources)
        return [] if account.translated_ticket_sources.nil?
        account.translated_ticket_sources.filter_map do |src|
          [src[:name], src[:choice_id]] if src[:visible]
        end
      end

      # Gets category options for an account
      # @param account [Account] The account
      # @return [Array] Array of category options
      def get_category_options(account = nil)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] getting category options for account: #{account}"
        account ||= Account.current
        return [] unless account.respond_to?(:shared_picklist_value_from_cache)
        return [] if account.shared_picklist_value_from_cache.nil?
        account.shared_picklist_value_from_cache
      end

      # Gets department options for an account
      # @param account [Account] The account
      # @return [Array] Array of department options
      def get_department_options(account = nil)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] getting department options for account: #{account}"
        account ||= Account.current
        return [] unless account.respond_to?(:departments)
        departments = account.departments
        return [] if departments.nil?
        departments.map { |e| [e.name, e.id] }
      end

      # Gets group options for an account
      # @param account [Account] The account
      # @return [Array] Array of group options
      def get_group_options(account = nil)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] getting group options for account: #{account}"
        account ||= Account.current
        return [] unless account.respond_to?(:groups_from_cache)
        groups = account.groups_from_cache
        return [] if groups.nil?
        groups.map { |c| [c.name, c.id] }
      end

      # Gets status options for an account and entity type
      # @param account [Account] The account
      # @param entity_type [String] The entity type
      # @param module_name [String] The module name
      # @return [Array] Array of status options
      def get_status_options(account, entity_type, module_name = nil)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] getting status options for account: #{account} and entity_type: #{entity_type} and module_name: #{module_name}"
        if entity_type == "ticket"
          Helpdesk::TicketStatus.statuses_from_cache(account)
        else
          Itil::Status.fetch_itil_statuses(account, module_name, nil)
        end
      end

      # Gets priority options for an account and entity type
      # @param account [Account] The account
      # @param entity_type [String] The entity type
      # @return [Array] Array of priority options
      def get_priority_options(account, entity_type)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] getting priority options for account: #{account} and entity_type: #{entity_type}"
        case entity_type
        when "change"
          return [] unless defined?(Itil::ChangeConstants)
          Itil::ChangeConstants.priorities_list
        when "problem"
          return [] unless defined?(Itil::ProblemConstants)
          Itil::ProblemConstants.priorities_list
        when "release"
          return [] unless defined?(Itil::ReleaseConstants)
          Itil::ReleaseConstants.priorities_list
        else
          []
        end
      end

      # Gets impact options for an account and entity type
      # @param account [Account] The account
      # @param entity_type [String] The entity type
      # @return [Array] Array of impact options
      def get_impact_options(account, entity_type)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] getting impact options for account: #{account} and entity_type: #{entity_type}"
        case entity_type
        when "change"
          return [] unless defined?(Itil::ChangeConstants)
          Itil::ChangeConstants.impact_list
        when "problem"
          return [] unless defined?(Itil::ProblemConstants)
          Itil::ProblemConstants.impact_list
        when "release"
          return [] unless defined?(Itil::ReleaseConstants)
          Itil::ReleaseConstants.impact_list
        else
          []
        end
      end

      # Gets custom multi lookup options
      # @param field [Object] The field object
      # @param account [Account] The current account
      # @param workspace [Workspace] The current workspace
      # @return [Array] Array of lookup options
      def get_custom_lookup_options(field, account, workspace)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] getting custom multi lookup options for field: #{field} and account: #{account} and workspace: #{workspace}"
        if field.bo_lookup?
          build_bo_lookup_options(field)
        else
          build_standard_lookup_options(field)
        end
      end

      # ============================================================================
      # PRIVATE METHODS
      # ============================================================================

      private

      # Filters a single field
      # @param field [Array] The field data [field_object, field_options]
      # @param filter_conditions [Array] The filter conditions
      # @param sort_order [Hash] The sort order configuration
      # @return [Array] Filtered field data
      def filter_single_field(field, filter_conditions, sort_order)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] filtering single field for field: #{field} and filter_conditions: #{filter_conditions} and sort_order: #{sort_order}"
        field_object = field[0]
        field_options = field[1]
        if field_object.field_type == CUSTOM_MULTI_LOOKUP || field_object.field_type == CUSTOM_LOOKUP || field_object.field_type == CUSTOM_LOOKUP_BIGINT
          filter_custom_multi_lookup_field(field_object, field_options, filter_conditions, sort_order)
        elsif field_object.field_type == DEFAULT_CATEGORY || field_object.field_type == NESTED_FIELD
          filter_nested_field(field, filter_conditions)
        else
          filter_standard_field(field_options, filter_conditions)
        end
      end

      # Filters custom multi lookup field
      # @param field_object [Object] The field object
      # @param field_options [Array] The field options
      # @param filter_conditions [Array] The filter conditions
      # @param sort_order [Hash] The sort order configuration
      # @return [Array] Filtered field data
      def filter_custom_multi_lookup_field(field_object, field_options, filter_conditions, sort_order)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] filtering custom multi lookup field for field_object: #{field_object} and field_options: #{field_options} and filter_conditions: #{filter_conditions} and sort_order: #{sort_order}"
        is_custom_object = field_options[1]
        if is_custom_object
          # Handle custom objects
          results = Va::Evaluators::CustomObjectEvaluator.new(flow_root, workflow, evaluate_on, doer, execution_job_id).safe_send(:filter_objects,
            field_options[0], filter_conditions, sort_order
          )
          [results, true]
        else
          # Handle standard objects
          first_object = field_options[0].is_a?(Array) ? field_options[0][0] : field_options[0]
          evaluator_class = get_evaluator_class(first_object.name, field_object.data_source)
          results = evaluator_class.new(flow_root, workflow, evaluate_on, doer, execution_job_id).safe_send(:filter_objects,
            field_options[0], filter_conditions, sort_order
          )
          [results, false]
        end
      end

      # Filters standard field
      # @param field_options [Array] The field options
      # @param filter_conditions [Array] The filter conditions
      # @return [Array] Filtered field options
      def filter_standard_field(field_options, filter_conditions)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] filtering standard field for field_options: #{field_options} and filter_conditions: #{filter_conditions}"
        return [] if field_options.blank? || filter_conditions.blank?
        fields_hash = build_fields_hash(field_options)
        results = Set.new
        filter_conditions.each do |condition|
          process_filter_condition(condition, fields_hash, field_options, results)
        end
        results.to_a.compact
      end

      def build_fields_hash(field_options)
        field_options.each_with_object({}) do |item, hash|
          hash[item[1].to_s] = item if valid_field_item?(item)
        end
      end

      def valid_field_item?(item)
        item.present? && item.is_a?(Array) && item.length >= 2
      end

      def process_filter_condition(condition, fields_hash, field_options, results)
        condition = condition.with_indifferent_access
        field_hash = { "#{condition[:name]}" => "INTEGER" }.freeze
        query = filter_query([condition], original_evaluate_on || evaluate_on, field_hash)
        filtered_ids = Array(query["id"])
        filtered_ids.each do |filtered_id|
          filtered_id = filtered_id.is_a?(Hash) ? filtered_id[:id] : filtered_id
          matched_field = find_matched_field(fields_hash, field_options, filtered_id)
          results << matched_field if matched_field.present?
        end
      end

      def find_matched_field(fields_hash, field_options, filtered_id)
        matched_field = fields_hash[filtered_id.to_s]
        return matched_field if matched_field.present?
        # Handle inconsistency between reader and ITSM modules
        fields_hash_by_id = build_fields_hash_by_id(field_options)
        fields_hash_by_id[filtered_id.to_s]
      end

      def build_fields_hash_by_id(field_options)
        field_options.each_with_object({}) do |item, hash|
          hash[item[0].to_s] = item if valid_field_item?(item)
        end
      end

      # Extracts values from a filtered field
      # @param filtered_field [Array] The filtered field data [field_object, filtered_data]
      # @return [Hash] Extracted field values
      def extract_field_values(filtered_field)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] extracting field values for filtered_field: #{filtered_field}"
        field_object = filtered_field[0]
        filtered_data = filtered_field[1]
        if field_object.field_type == CUSTOM_MULTI_LOOKUP || field_object.field_type == CUSTOM_LOOKUP || field_object.field_type == CUSTOM_LOOKUP_BIGINT
          extract_custom_multi_lookup_values(field_object, filtered_data)
        elsif field_object.field_type == DEFAULT_CATEGORY || field_object.field_type == NESTED_FIELD
          extract_nested_field_values(field_object, filtered_data)
        else
          extract_standard_field_values(field_object, filtered_data)
        end
      end

      # Extracts values from custom multi lookup field
      # @param field_object [Object] The field object
      # @param filtered_data [Array] The filtered data
      # @return [Hash] Extracted values
      def extract_custom_multi_lookup_values(field_object, filtered_data)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] extracting custom multi lookup values for field_object: #{field_object} and filtered_data: #{filtered_data}"
        return [] if filtered_data[0].blank?
        is_custom_object = filtered_data[1]
        if is_custom_object
          # Handle custom objects
          Va::Evaluators::CustomObjectEvaluator.new(flow_root, workflow, evaluate_on, doer, execution_job_id).get_values(filtered_data[0])
        else
          # Handle standard objects
          first_object = filtered_data[0].is_a?(Array) ? filtered_data[0][0] : filtered_data[0]
          evaluator_class = get_evaluator_class(first_object.class.name, field_object.data_source)
          evaluator_class.new(flow_root, workflow, evaluate_on, doer, execution_job_id).get_values(filtered_data[0])
        end
      end

      # Extracts values from standard field
      # @param field_object [Object] The field object
      # @param filtered_data [Array] The filtered data
      # @return [Hash] Extracted values
      def extract_standard_field_values(field_object, filtered_data)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] extracting standard field values for field_object: #{field_object} and filtered_data: #{filtered_data}"
        return {}.with_indifferent_access if filtered_data.blank?
        values = []
        values.reserve(filtered_data.length) if filtered_data.respond_to?(:reserve)
        filtered_data.each do |item|
          if item.present? && item.is_a?(Array) && item.length == 2
            resolved_value = (field_object.field_type == CUSTOM_MULTI_SELECT_DROPDOWN) ? { display_id: item.last, value: item.first } : ([DEFAULT_TICKET_TYPE].include?(field_object.field_type) ? item.first : item.last)
            values << resolved_value
          end
        end
        field_value = (field_object.field_type == CUSTOM_MULTI_SELECT_DROPDOWN) ? values : values.first
        field_value
      end

      # Gets evaluator class for standard objects
      # @param data_source [Object] The data source object
      # @return [Class] The evaluator class
      def get_evaluator_class(data_source, object_source)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] getting evaluator class for data_source: #{data_source}"
        class_name = case data_source.to_s
                    when "Cmdb::Location"
                      "LocationEvaluator"
                    when "User"
                      case LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[object_source].to_s
                      when 'agents'
                        "AgentEvaluator"
                      when 'requesters'
                        "RequesterEvaluator"
                      else
                        "AllUsersEvaluator"
                      end
                    when "Cmdb::ConfigItem"
                      "AssetEvaluator"
                    when "Itil::Department"
                      "DepartmentEvaluator"
                    when "Group"
                      "GroupEvaluator"
                    when "Itil::Vendor"
                      "VendorEvaluator"
                    else
                      raise "Invalid data source: #{data_source.name}"
        end
        "Va::Evaluators::#{class_name}".constantize
      end

      # Builds BO lookup options
      # @param field [Object] The field object
      # @return [Array] BO lookup options
      def build_bo_lookup_options(field)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] building bo lookup options for field: #{field}"
        lego_objects = []
        @lego_field_hash, field_hash, lego_entity, lego_entity_data = field_hash(field.bo_id)
        return [] if lego_entity.blank?
        lego_objects << {
          field_hash: field_hash,
          lego_entity: lego_entity,
          lego_entity_data: lego_entity_data
        }
        [lego_objects, true]
      end

      # Builds standard lookup options
      # @param field [Object] The field object
      # @return [Array] Standard lookup options
      def build_standard_lookup_options(field)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] building standard lookup options for field: #{field}"
        data_source_class = LookupFields::Constants::DATA_SOURCE_CLASSES[field.data_source].constantize
        [data_source_class.all, false]
      end

      # Validates field-specific input parameters
      # @param field_names [Array<String>] Array of field names
      # @param filter_condition [Hash, Array] The filter condition
      # @param sort_order [Hash] The sort order configuration
      def validate_field_inputs!(field_names, filter_condition, sort_order)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] validating field inputs for field_names: #{field_names} and filter_condition: #{filter_condition} and sort_order: #{sort_order}"
        validate_field_names!(field_names)
        validate_filter_condition!(filter_condition)
        validate_sort_order!(sort_order)
      end

      # Validates field_names parameter for field evaluators
      # @param field_names [Array<String>] Array of field names
      def validate_field_names!(field_names)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] validating field names for field_names: #{field_names}"
        return if field_names.nil? || field_names.is_a?(Array)
        raise InvalidFieldIdsError, "field_names must be an Array, got #{field_names.class}"
      end

      # Validates evaluate_on parameter for field evaluators
      def validate_evaluate_on!
        Rails.logger.info "[FIELD_EVALUATOR_BASE] validating evaluate_on for evaluate_on: #{evaluate_on}"
        return if evaluate_on.present?
        raise EvaluationError, "Invalid Configuration"
      end

      # Validates filter_condition parameter for field evaluators
      # @param filter_condition [Hash, Array] The filter condition
      def validate_filter_condition!(filter_condition)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] validating filter condition for filter_condition: #{filter_condition}"
        return if filter_condition.nil? || filter_condition.is_a?(Hash) || filter_condition.is_a?(Array)
        raise InvalidFilterConditionError, "filter_condition must be nil, Hash, or Array, got #{filter_condition.class}"
      end

      # Validates sort_order parameter for field evaluators
      # @param sort_order [Hash] The sort order configuration
      def validate_sort_order!(sort_order)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] validating sort order for sort_order: #{sort_order}"
        return if sort_order.nil? || sort_order.is_a?(Hash)
        raise EvaluationError, "Invalid Configuration"
      end

      # Helper method to generate nested field keys to avoid RuboCop Naming/VariableNumber issues
      def nested_field_dd_one
        "nested_field_dd_1".to_sym
      end

      def nested_field_dd_one_value
        "nested_field_dd_1_value".to_sym
      end

      def filter_nested_field(field, filter_conditions)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] filtering nested field for field: #{field} and filter_conditions: #{filter_conditions}"
        results = Set.new
        filter_conditions.each do |condition|
          process_nested_condition(condition, field, results)
        end
        Rails.logger.info "[FIELD_EVALUATOR_BASE] results: #{results}"
        results.to_a.compact
      end

      def process_nested_condition(condition, field, results)
        condition = condition.with_indifferent_access
        module_field = field[0]
        setup_condition_for_nested_field(condition, module_field, field)
        query = execute_nested_filter_query(condition)
        process_nested_query_results(query, condition, field, results)
      end

      def setup_condition_for_nested_field(condition, module_field, field)
        condition[:name] = extract_field_name(module_field)
        condition[:field_type] = extract_field_type(module_field)
        condition[:rule_type] = "nested_rule"
        condition[:nested_rules] = build_nested_rules(module_field, field)
      end

      def extract_field_name(module_field)
        module_field.is_a?(Hash) ? module_field[:name] : module_field.name
      end

      def extract_field_type(module_field)
        module_field.is_a?(Hash) ? module_field[:field_type] : module_field.field_type
      end

      def build_nested_rules(module_field, field)
        nested_field = determine_nested_field_type(field)
        module_field.send(nested_field).map do |mod_field|
          {
            name: extract_nested_field_name(mod_field),
            value: "",
            column_name: extract_nested_column_name(mod_field)
          }
        end
      end

      def determine_nested_field_type(field)
        field.is_a?(Helpdesk::TicketField) ? :nested_ticket_fields : :nested_fields
      end

      def extract_nested_field_name(mod_field)
        mod_field.is_a?(Hash) ? mod_field["name"] : mod_field.name
      end

      def extract_nested_column_name(mod_field)
        mod_field.is_a?(Hash) ? mod_field["name"] : mod_field.column_name
      end

      def execute_nested_filter_query(condition)
        field_hash = build_nested_field_hash(condition)
        filter_query([condition], original_evaluate_on || evaluate_on, field_hash)
      end

      def build_nested_field_hash(condition)
        field_arr = [condition[:name]]
        field_arr.concat(condition[:nested_rules].map { |rule| rule[:name] })
        { condition[:name] => field_arr }
      end

      def process_nested_query_results(query, condition, field, results)
        level1_filtered_fields = filter_level1_fields(field[1], query, condition[:name])
        if level1_filtered_fields.present?
          results << nested_filtering(level1_filtered_fields, condition[:nested_rules], 0, condition[:nested_rules].length)
        else
          results << (%w(subflow input output).include?(condition[:parent_type]) ? fetch_sf_nested_data(query, field[1]) : fetch_reader_nested_data(query, field[1]))
        end
        results
      end

      def filter_level1_fields(field_options, query, condition_name)
        field_options.filter_map do |item|
          item if item[nested_field_dd_one] == query[condition_name]
        end
      end

      def fetch_reader_nested_data(query, field_options)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] fetching reader nested dd for query: #{query} and field_options: #{field_options}"
        nested_fields = extract_nested_fields_from_query(query)
        return nil unless nested_fields
        filtered_options = filter_options_by_levels(field_options, nested_fields)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] Final filtered_options: #{filtered_options}"
        [filtered_options.first]
      end

      def fetch_sf_nested_data(query, field_options)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] fetching subflow input nested dd for query: #{query} and field_options: #{field_options}"
        return nil if query.blank?
        filtered_options = filter_options_by_levels_for_subflow(field_options, query)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] Final filtered_options: #{filtered_options}"
        [filtered_options.first]
      end

      def filter_options_by_levels_for_subflow(field_options, nested_fields)
        filtered_options = field_options
        (1..3).each do |level|
          field_key = "nested_field_dd_#{level}_value".to_sym
          dd_value = nested_fields.to_a[level - 1][1] rescue nil
          return filtered_options if dd_value.nil?
          log_filtering_operation(level, field_key, dd_value, filtered_options)
          filtered_options = filtered_options.select { |item| item[field_key] == dd_value }
          break if filtered_options.empty?
        end
        filtered_options
      end

      def extract_nested_fields_from_query(query)
        query.each do |_category_key, category_value|
          return category_value["nested_fields"] if category_value.is_a?(Hash) && category_value["nested_fields"]
        end
        nil
      end

      def filter_options_by_levels(field_options, nested_fields)
        filtered_options = field_options
        (1..3).each do |level|
          filtered_options = filter_options_by_level(filtered_options, nested_fields, level)
          break if filtered_options.empty?
        end
        filtered_options
      end

      def filter_options_by_level(filtered_options, nested_fields, level)
        matching_key = find_matching_key_for_level(nested_fields, level)
        return filtered_options unless matching_key
        dd_value = nested_fields[matching_key]
        return filtered_options if dd_value.nil?
        field_key = "nested_field_dd_#{level}_value".to_sym
        log_filtering_operation(level, field_key, dd_value, filtered_options)
        filtered_options.select { |item| item[field_key] == dd_value }
      end

      def find_matching_key_for_level(nested_fields, level)
        nested_fields.keys.find { |key| key.to_s.end_with?("dd#{level}_value") }
      end

      def log_filtering_operation(level, field_key, dd_value, filtered_options)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] Filtering level #{level}: #{field_key} = #{dd_value}"
        Rails.logger.info "[FIELD_EVALUATOR_BASE] Before filtering: #{filtered_options.length} options"
        Rails.logger.info "[FIELD_EVALUATOR_BASE] After filtering: #{filtered_options.length} options"
      end

      def nested_filtering(nested_field_data, nested_rules, level, length)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] nested filtering for nested_field_data: #{nested_field_data} and nested_rules: #{nested_rules} and level: #{level} and length: #{length}"
        return nested_field_data if level >= length || nested_field_data.blank?
        subcategory_value = nested_rules[level][:value]
        # return nested_field_data if subcategory_value.blank?
        next_level_key = "nested_field_dd_#{level + 2}".to_sym
        filtered_data = nested_field_data.filter_map { |item| (item.dig(next_level_key) == subcategory_value) ? item : nil }
        # Handle for nil/empty cases - if there is available combination with nil it gets picked up else the previous combination is returned
        filtered_data = nested_field_data if filtered_data.blank?
        nested_filtering(filtered_data, nested_rules, level + 1, length)
      end

      def flatten_nested_data(data, level = 1, parent_items = [])
        Rails.logger.info "[FIELD_EVALUATOR_BASE] flattening nested data for data: #{data} and level: #{level} and parent_items: #{parent_items}"
        return [] if data.blank?
        result = []
        data.try(:each) do |item|
          next if item.blank?
          current_items = parent_items + [{display_id: item[:display_id] || item[:id], value: item[:value]}]
          # Create flat record for current level
          flat_record = build_flat_record(current_items)
          result << flat_record
          # Recursively process nested options
          if item[:nested_options]&.any?
            nested_result = flatten_nested_data(item[:nested_options], level + 1, current_items)
            result.concat(nested_result)
          end
        end
        result
      end

      # Builds a flat record from current items to avoid repeated string interpolation
      # @param current_items [Array] Array of items with display_id and value
      # @return [Hash] Flat record with nested field keys
      def build_flat_record(current_items)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] building flat record for current_items: #{current_items}"
        flat_record = {}
        index = 0
        while index < current_items.length
          item_data = current_items[index]
          level = index + 1
          flat_record["nested_field_dd_#{level}".to_sym] = item_data[:display_id] || item_data[:id]
          flat_record["nested_field_dd_#{level}_value".to_sym] = item_data[:value]
          index += 1
        end
        flat_record
      end

      # Optimized method to extract nested field values
      # @param field [Object] The field object
      # @param filtered_data [Array] The filtered data
      # @return [Hash] Extracted field values with indifferent access
      def extract_nested_field_values(field, filtered_data)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] extracting nested field values for field: #{field} and filtered_data: #{filtered_data}"
        return {}.with_indifferent_access if filtered_data.blank? || filtered_data[0].blank?
        # Process only the first item as the original logic suggests
        items = filtered_data[0]
        field_values = []
        items.each do |item|
          next if item.blank?
          # Extract main field values
          response = {}
          main_field_name = field.field_name.to_s
          consolidated_field_name = "value"
          response[main_field_name] = item[nested_field_dd_one_value]
          response[consolidated_field_name] = response[main_field_name]
          # Extract nested field values efficiently
          if field.nested_fields
            index = 0
            while index < field.nested_fields.length
              nested_field = field.nested_fields[index]
              nested_level = index + 2
              nested_field_name = nested_field.field_name.to_s
              # Use string interpolation once per field
              value_key = "nested_field_dd_#{nested_level}_value".to_sym
              response[nested_field_name] = item[value_key]
              response[consolidated_field_name] = "#{response[consolidated_field_name]},#{item[value_key]}" if response[consolidated_field_name].present? && item[value_key].present?
              index += 1
            end
          end
          field_values << response.with_indifferent_access
        end
        field_values.first
      end
    end
  end
end
