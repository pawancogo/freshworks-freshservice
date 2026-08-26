# frozen_string_literal: true

module Va
  module Evaluators
    # Common mixin for object evaluators to reduce code duplication
    module CommonObjectEvaluatorMixin
      extend ActiveSupport::Concern

      # Common filtering logic for object evaluators
      # @param objects [ActiveRecord::Relation] The objects to filter
      # @param evaluate_on [Object] The evaluation context
      # @param filter_condition [Hash, Array] The filter condition
      # @param sort_order [Hash] The sort order configuration
      # @param field_hash_method [Symbol] The method to get field hash
      # @param entity_type [Symbol] The entity type for filtering
      # @return [ActiveRecord::Relation] Filtered objects
      def common_filter_objects(objects, evaluate_on, filter_condition, sort_order, field_hash_method, entity_type)
        Rails.logger.info "[COMMON_OBJECT_EVALUATOR_MIXIN] filtering objects for objects: #{objects} and evaluate_on: #{evaluate_on} and filter_condition: #{filter_condition} and sort_order: #{sort_order} and field_hash_method: #{field_hash_method} and entity_type: #{entity_type}"
        return [] if objects.blank?
        filter = filter_query(filter_condition, evaluate_on, send(field_hash_method), entity_type)
        Rails.logger.info "[COMMON_OBJECT_EVALUATOR_MIXIN] filter: #{filter}"
        filtered_items = objects.where(filter)
        Rails.logger.info "[COMMON_OBJECT_EVALUATOR_MIXIN] filtered_items: #{filtered_items}"
        apply_sorting(filtered_items, sort_order)
      end

      # Common value extraction for simple object attributes
      # @param filtered_objects [ActiveRecord::Relation] The filtered objects
      # @param attribute [Symbol] The attribute to extract
      # @return [Array] Array of extracted values
      def common_get_values(filtered_objects, attribute = :name)
        Rails.logger.info "[COMMON_OBJECT_EVALUATOR_MIXIN] getting values for filtered_objects: #{filtered_objects.inspect} and attribute: #{attribute}"
        return [] if filtered_objects.blank?
        filtered_objects.pluck(attribute)
      end

      # Common value extraction for full object attributes
      # @param filtered_objects [ActiveRecord::Relation] The filtered objects
      # @return [Array] Array of object attributes
      def common_get_full_values(filtered_objects)
        Rails.logger.info "[COMMON_OBJECT_EVALUATOR_MIXIN] getting full values for filtered_objects: #{filtered_objects}"
        return [] if filtered_objects.blank?
        filtered_objects.find_each.map(&:attributes)
      end

      # Common fetch objects with scope
      # @param object_ids [Array<Integer>, nil] Array of object ids
      # @param scope [ActiveRecord::Relation] The base scope
      # @return [ActiveRecord::Relation] The filtered scope
      def common_fetch_objects(object_ids, scope)
        Rails.logger.info "[COMMON_OBJECT_EVALUATOR_MIXIN] fetching objects for object_ids: #{object_ids} and scope: #{scope}"
        return [] if object_ids.blank?
        scope.where(id: normalize_object_ids(object_ids))
      end

      def common_fetch_user_objects(object_ids)
        Rails.logger.info "[COMMON_OBJECT_EVALUATOR_MIXIN] fetching user objects for object_ids: #{object_ids}"
        return [] if object_ids.blank?
        get_current_scoper.users.where(id: normalize_object_ids(object_ids))
      end

      # Common fetch objects with account-based scope
      # @param object_ids [Array<Integer>, nil] Array of object ids
      # @param account_method [Symbol] The account method to call
      # @return [ActiveRecord::Relation] The filtered scope
      def common_fetch_account_objects(object_ids, account_method)
        Rails.logger.info "[COMMON_OBJECT_EVALUATOR_MIXIN] fetching account objects for object_ids: #{object_ids} and account_method: #{account_method}"
        scope = Account.current.send(account_method)
        # Include associations that are accessed in the blueprints to prevent N+1 queries
        includes_associations = case account_method.to_sym
        when :users, :requesters
          [:departments, :requester_groups, :user_emails, :avatar, flexifield: :reporting_manager]
        else
          []
        end
        scope = scope.includes(includes_associations) if includes_associations.any?
        common_fetch_objects(object_ids, scope)
      end

      # Common fetch objects with scoper-based scope
      # @param object_ids [Array<Integer>, nil] Array of object ids
      # @param scoper_method [Symbol] The scoper method to call
      # @return [ActiveRecord::Relation] The filtered scope
      def common_fetch_scoper_objects(object_ids, scoper_method)
        Rails.logger.info "[COMMON_OBJECT_EVALUATOR_MIXIN] fetching scoper objects for object_ids: #{object_ids} and scoper_method: #{scoper_method}"
        scoper = get_current_scoper
        scope = scoper.send(scoper_method)
        common_fetch_objects(object_ids, scope)
      end

      # Gets the current scoper (workspace or account)
      # @return [Workspace, Account] The current scoper
      def get_current_scoper
        workspace = Workspace.current
        account = Account.current
        return account if workspace.blank?
        workspace.global_workspace? ? account : workspace
      end

      # Safely converts object_ids to array
      # @param object_ids [Array<Integer>, Integer, nil] The object ids
      # @return [Array<Integer>] Array of object ids
      def normalize_object_ids(object_ids)
        return [] if object_ids.blank?
        Array(object_ids).compact.uniq
      end

      # Applies sorting to a relation or array
      # @param objects [ActiveRecord::Relation, Array] The objects to sort
      # @param sort_order [Hash] The sort order configuration
      # @param limit [Integer] Optional limit for large datasets
      # @return [ActiveRecord::Relation, Array] The sorted objects
      def apply_sorting(objects, sort_order, limit = nil)
        Rails.logger.info "[COMMON_OBJECT_EVALUATOR_MIXIN] applying sorting to objects: #{objects.respond_to?(:size) ? objects.size : 'unknown'} objects and sort_order: #{sort_order}"
        return objects if sort_order.blank? || sort_order[:sort_by].blank? || sort_order[:order_by].blank?
        # Handle ActiveRecord::Relation
        if objects.is_a?(ActiveRecord::Relation)
          order_direction = sort_order[:order_by].to_s.downcase
          return objects unless %w[asc desc].include?(order_direction)
          return objects.order(sort_order[:sort_by] => order_direction)
        end
        # Handle Array - delegate to optimized sorting
        return apply_optimized_sorting(objects, sort_order[:sort_by].to_s, sort_order[:order_by].to_s.downcase, limit || 1_000_000) if objects.is_a?(Array)
        objects
      end

      # Processes objects in batches for memory efficiency
      # @param objects [ActiveRecord::Relation] The objects to process
      # @param batch_size [Integer] The batch size
      # @yield [batch] The current batch of objects
      # @return [Array] The processed results
      def process_in_batches(objects, batch_size = 100)
        results = []
        objects.find_in_batches(batch_size: batch_size) do |batch|
          batch_results = yield(batch)
          results.concat(Array(batch_results))
        end
        results
      end

      # Limits the number of results for performance
      # @param relation [ActiveRecord::Relation] The relation to limit
      # @param limit [Integer] The maximum number of results
      # @return [ActiveRecord::Relation] The limited relation
      def apply_limit(relation, limit = 1_000_000)
        relation.limit(limit)
      end

      # Optimized sorting implementation for all datasets
      # Uses efficient array-based sorting with memory management to handle
      # large datasets (up to 1M+ objects) while maintaining performance.
      #
      # Performance Features:
      # - Batch processing to manage memory usage
      # - Intermediate result limiting to prevent memory overflow
      # - Efficient timestamp extraction and comparison
      # - No reverse operations for better performance
      #
      # @param objects [Array] The array of objects to sort
      # @param sort_by [String] The field to sort by (created_at, updated_at, bo_created_at, bo_updated_at)
      # @param order_direction [String] The sort direction (asc, desc)
      # @param limit [Integer] Maximum number of results to return
      # @return [Array] The sorted array of objects (limited)
      def apply_optimized_sorting(objects, sort_by, order_direction, limit)
        Rails.logger.info "[COMMON_OBJECT_EVALUATOR_MIXIN] Using optimized sorting for #{objects.size} objects, limit: #{limit}"
        all_timestamped_objects = process_objects_in_batches(objects, sort_by, limit)
        final_results = extract_final_results(all_timestamped_objects, order_direction, limit)
        Rails.logger.info "[COMMON_OBJECT_EVALUATOR_MIXIN] Optimized sorting completed, returning #{final_results.size} objects"
        final_results
      end

      def process_objects_in_batches(objects, sort_by, limit)
        all_timestamped_objects = []
        objects.each_slice(100) do |batch|
          batch.each do |obj|
            timestamp = extract_timestamp_value(obj, sort_by)
            next if timestamp.nil?
            all_timestamped_objects << [timestamp.to_f, obj]
          end
          limit_intermediate_results(all_timestamped_objects, limit)
        end
        all_timestamped_objects
      end

      def limit_intermediate_results(all_timestamped_objects, limit)
        return unless all_timestamped_objects.size > limit * 3
        all_timestamped_objects.sort_by! { |timestamp, _| timestamp }
        all_timestamped_objects.replace(
          all_timestamped_objects.first(limit * 2)
        )
      end

      def extract_final_results(all_timestamped_objects, order_direction, limit)
        all_timestamped_objects.sort_by! { |timestamp, _| timestamp }
        results = (order_direction == 'desc') ?
          all_timestamped_objects.last(limit) :
          all_timestamped_objects.first(limit)
        results.map { |_, obj| obj }
      end

      # Extracts timestamp value from an object using the specified field
      # This method safely extracts timestamp values from objects, handling
      # various data types and formats while ensuring consistent comparison.
      #
      # Supported field types:
      # - created_at, updated_at (standard Rails timestamps)
      # - bo_created_at, bo_updated_at (business object timestamps)
      #
      # @param object [Object] The object to extract timestamp from
      # @param field [String] The timestamp field name
      # @return [Time, DateTime, nil] The extracted timestamp value
      def extract_timestamp_value(object, field)
        return nil if object.nil?
        # Try to get the value using method call first
        if object.respond_to?(field)
          value = object.send(field)
        elsif object.respond_to?(:[])
          value = object[field]
        else
          return nil
        end
        # Ensure we return a Time-like object for comparison
        case value
        when Time, DateTime
          value
        when Date
          value.to_time
        when String
          # Try to parse the string as a timestamp
          begin
            Time.zone.parse(value)
          rescue ArgumentError
            nil
          end
        else
          nil
        end
      end

      # ============================================================================
      # BLUEPRINT RENDERING HELPERS
      # ============================================================================

      # Common blueprint-based value extraction with projection strategy support
      # @param filtered_objects [ActiveRecord::Relation] The filtered objects
      # @param blueprint_class [Class] The blueprint class to use for rendering
      # @param projection_strategy [Symbol, String] The projection strategy
      # @param full_view [Symbol] The view to use for full projection
      # @param batch_size [Integer] The batch size for processing
      # @return [Array<Hash>] Array of rendered object attributes
      def common_get_blueprint_values(filtered_objects, blueprint_class, projection_strategy = :full, full_view = :workflow_evaluator_view, batch_size = 1000)
        Rails.logger.info "[COMMON_OBJECT_EVALUATOR_MIXIN] getting blueprint values for filtered_objects: #{filtered_objects.inspect} and projection_strategy: #{projection_strategy}"
        return [] if filtered_objects.blank?
        case projection_strategy
        when :full
          return blueprint_class.render_as_hash(filtered_objects, view: full_view)
        else
          strategy = get_projection_strategy(projection_strategy)
          return blueprint_class.render_as_hash(filtered_objects, view: strategy[:blueprint])
        end
      end

      # Common simple attribute extraction (for objects with just id/name)
      # @param filtered_objects [ActiveRecord::Relation] The filtered objects
      # @param attributes [Array<Symbol>] The attributes to extract
      # @param batch_size [Integer] The batch size for processing
      # @return [Array<Hash>] Array of object attributes
      def common_get_simple_values(filtered_objects, attributes = [:id, :name], batch_size = 1000)
        Rails.logger.info "[COMMON_OBJECT_EVALUATOR_MIXIN] getting simple values for filtered_objects: #{filtered_objects.inspect} and attributes: #{attributes}"
        return [] if filtered_objects.blank?
        results = []
        filtered_objects.each_slice(batch_size) do |batch_objects|
          batch_objects.each do |object|
            next if object.blank?
            attribute_hash = attributes.index_with { |attr| object.send(attr) }
            results << attribute_hash.as_json
          end
        end
        Rails.logger.info "[COMMON_OBJECT_EVALUATOR_MIXIN] simple results count: #{results.length}"
        results
      end

      # Common asset-specific value extraction with custom attribute building
      # @param filtered_objects [ActiveRecord::Relation] The filtered objects
      # @param projection_strategy [Symbol, String] The projection strategy
      # @param batch_size [Integer] The batch size for processing
      # @return [Array<Hash>] Array of asset attributes
      def common_get_asset_values(filtered_objects, projection_strategy = :full, batch_size = 1000)
        Rails.logger.info "[COMMON_OBJECT_EVALUATOR_MIXIN] getting asset values for filtered_objects: #{filtered_objects.inspect} and projection_strategy: #{projection_strategy}"
        return [] if filtered_objects.blank?
        case projection_strategy
        when :full
          # Use blueprint for full projection with custom attribute building
          return blueprint_class.render_as_hash(filtered_objects, view: full_view_name)
        else
          # Use blueprint for other projection strategies
          strategy = get_projection_strategy(projection_strategy)
          return blueprint_class.render_as_hash(filtered_objects, view: strategy[:blueprint])
        end
      end

      # ============================================================================
      # CONFIGURATION HELPERS
      # ============================================================================

      # Gets the blueprint class for the evaluator
      # Override this method in subclasses to specify the blueprint class
      # @return [Class] The blueprint class
      def blueprint_class
        raise NotImplementedError, 'blueprint_class must be implemented by subclass'
      end

      # Gets the full view name for blueprint rendering
      # Override this method in subclasses to specify a custom view
      # @return [Symbol] The view name for full projection
      def full_view_name
        :workflow_evaluator_view
      end

      # Gets the attributes to extract for simple value extraction
      # Override this method in subclasses to specify custom attributes
      # @return [Array<Symbol>] The attributes to extract
      def simple_attributes
        [:id, :name]
      end

      # Determines if the evaluator should use blueprint rendering
      # Override this method in subclasses to specify rendering strategy
      # @return [Boolean] True if blueprint rendering should be used
      def use_blueprint_rendering?
        true
      end

      def json_response?
        true
      end

      # ============================================================================
      # FETCH OBJECTS CONFIGURATION
      # ============================================================================

      # Gets the fetch strategy for the evaluator
      # Override this method in subclasses to specify the fetch strategy
      # @return [Symbol] The fetch strategy (:account, :scoper, :model, :custom)
      def fetch_strategy
        :account  # Default to account-based fetching
      end

      # Gets the method name for account-based fetching
      # Override this method in subclasses to specify the account method
      # @return [Symbol] The account method name
      def account_method
        evaluate_object_type.to_sym
      end

      # Gets the method name for scoper-based fetching
      # Override this method in subclasses to specify the scoper method
      # @return [Symbol] The scoper method name
      def scoper_method
        evaluate_object_type.to_sym
      end

      # Gets the model class for direct model fetching
      # Override this method in subclasses to specify the model class
      # @return [Class] The model class
      def model_class
        evaluate_model_name.constantize
      end

      # Gets the base scope for model fetching
      # Override this method in subclasses to specify custom scopes
      # @return [ActiveRecord::Relation] The base scope
      def base_scope
        model_class.all
      end

      # Gets the includes for eager loading
      # Override this method in subclasses to specify associations to preload
      # @return [Array<Symbol>, Hash] The associations to include
      def fetch_includes
        []
      end

      # Determines if the evaluator should use custom fetch logic
      # Override this method in subclasses to specify custom fetching
      # @return [Boolean] True if custom fetch logic should be used
      def use_custom_fetch?
        false
      end
    end
  end
end
