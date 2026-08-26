# frozen_string_literal: true

module ListView
  module Models
    # Generic base filter for ListView Framework
    # All custom filters for any entity inherit from this
    class BaseFilter < Wf::Filter
      include ListView::Framework::AdvancedFilterNormalizer
      include VisibilityAttributesConcern
      after_create :create_accessible
      after_update :save_accessible
      after_find :load_query_hash_from_data

      attr_accessor :query_hash, :advanced_query_hash

      # Filters records accessible to the given user based on visibility settings
      scope :accessible_to_user, lambda { |user|
        left_joins(:accessibles)
          .where('wf_filters.user_id = ? OR admin_user_accesses.visibility IN (?)',
                 user.id,
                 [Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]])
          .distinct
      }

      def initialize(model_class_name = nil, opts = {})
        super(model_class_name, opts)
      end

      # Override to prevent Wf::Filter from trying to constantize model_class_name
      # ListView filters are metadata-only (store query_hash, don't execute queries)
      # So we don't need actual model columns
      def model_columns
        []
      end

      # Get entity configuration
      def entity_config
        @entity_config ||= begin
          # Use explicitly set entity_key if available (passed from controller)
          if @entity_key
            ListView::Framework::EntityRegistry.get_config(@entity_key)
          else
            # Fallback: Extract module and entity from model_class_name
            # e.g., "Journeys::JourneyRequestActivity" -> "journeys.journey_request_activity"
            model_parts = model_class_name.split('::')
            module_name = model_parts.first.underscore
            entity_name = model_parts.last.underscore
            entity_key = "#{module_name}.#{entity_name}"

            ListView::Framework::EntityRegistry.get_config(entity_key)
          end
        rescue => e
          Rails.logger.error "[ListView::BaseFilter] Failed to load entity config for #{model_class_name}: #{e.message}"
          nil
        end
      end

      # Default filters from entity config
      def self.default_filters(entity_key)
        config = ListView::Framework::EntityRegistry.get_config(entity_key)
        config.default_filters
      end

      # Deserialize from API parameters
      def deserialize_from_params(params)
        set_basic_attributes(params)      # Set entity_key and model_class_name FIRST
        initialize_filter_state(params)   # Then initialize state (needs entity_config)
        process_query_hash(params)        # Then process query hash or advanced_query_hash
        self.user_id = User.current.id
        self
      end

      # Serialize to parameters format
      # This is stored in the `data` column by Wf::Filter's before_save callback
      def serialize_to_params(merge_params = {})
        {
          wf_type: self.class.name,
          wf_match: match,
          wf_model: model_class_name,
          wf_order: order,
          wf_order_type: order_type,
          wf_per_page: per_page,
          wf_name: name,  # Include name so it's persisted in data column
          data_hash: query_hash || [],  # Store query_hash as data_hash
          advanced_data_hash: advanced_query_hash  # Store advanced_query_hash as advanced_data_hash
        }.merge(merge_params)
      end

      # Extract data for API responses
      # Reads from saved data column, falls back to defaults
      def extract_data
        saved_data = (data || {}).with_indifferent_access
        {
          id: id,
          name: name,
          query_hash: query_hash || [],
          advanced_query_hash: advanced_query_hash,
          order_by: saved_data[:wf_order] || default_order,
          order_type: saved_data[:wf_order_type] || default_order_type,
          per_page: saved_data[:wf_per_page] || default_per_page,
          user_id: user_id,
          created_at: created_at,
          updated_at: updated_at
        }
      end

      # Check if user has permission to access this filter
      def permission?(user)
        return true if user.privilege?(:admin_tasks)
        return true if user_id == user.id

        # Check visibility through accessible
        return false unless accessible

        accessible.all_agents? ||
          (accessible.only_me? && accessible.user_id == user.id) ||
          (accessible.group_agents? && !user.agent_groups.find_by(group_id: accessible.group_id).nil?)
      end

      # Create visibility access record
      # Use permitted_visibility_attributes so ActionController::Parameters don't raise ForbiddenAttributesError
      def create_accessible
        return if visibility.blank?
        accessibles << Admin::UserAccess.new({ account_id: account_id }.merge(permitted_visibility_attributes))
        save
      end

      # Update visibility access record
      def save_accessible
        accessible&.update(permitted_visibility_attributes) if visibility.present?
      end

      # Get the first accessible record
      def accessible
        accessibles.first
      end

      # Get default order
      def default_order
        entity_config&.default_sort_field&.to_s || 'id'
      end

      # Get default order type
      def default_order_type
        entity_config&.default_sort_order || 'desc'
      end

      # Get default per page
      def default_per_page
        entity_config&.default_per_page || 30
      end

      private

      # Load query_hash and name from serialized data column after find
      # Wf::Filter stores filter data in the :data column using serialize_to_params
      # The name column in the table might be null, but data[:wf_name] has the actual name
      def load_query_hash_from_data
        return unless data.is_a?(Hash)
        data_hash = data.with_indifferent_access
        @query_hash = data_hash[:data_hash] || []
        @advanced_query_hash = data_hash[:advanced_data_hash]

        # Load name from serialized data if the name column is empty
        # This handles cases where name was only saved to data[:wf_name]
        self.name = data_hash[:wf_name] if name.blank? && data_hash[:wf_name].present?
      end

      # Initialize filter state variables
      def initialize_filter_state(params)
        @conditions = []
        @match = :and
        @key = params[:id] || id.to_s
        # Support both wf_per_page (legacy) and per_page (new) for compatibility
        @per_page = params[:wf_per_page] || params[:per_page] || default_per_page
        @page = params[:page] || 1
        # Support both wf_order_type (legacy) and order_type (new) for compatibility
        @order_type = params[:wf_order_type] || params[:order_type] || default_order_type
        # Support both wf_order (legacy) and order_by (new) for compatibility
        @order = params[:wf_order] || params[:order_by] || default_order
      end

      # Set basic attributes from params
      def set_basic_attributes(params)
        self.name = params[:filter_name].to_s.strip if params[:filter_name].present?
        # Support both wf_model (legacy) and model_class_name (new) for compatibility
        self.model_class_name = params[:wf_model] || params[:model_class_name] if params[:wf_model] || params[:model_class_name]
        @entity_key = params[:entity_key] if params[:entity_key]
      end

      # Process query hash and add conditions
      # Supports both basic (data_hash) and advanced (advanced_data_hash) formats
      def process_query_hash(params)
        action_hash = if params[:advanced_data_hash].present?
          process_advanced_query_hash(params[:advanced_data_hash])
        else
          process_basic_query_hash(params[:data_hash])
        end

        # Process all conditions for filter application
        Array.wrap(action_hash).each do |filter|
          next unless valid_filter?(filter)

          add_condition(filter['condition'], filter['operator'].to_sym, filter['value'])
        end
      end

      private

      # Process basic filter format: array of conditions
      def process_basic_query_hash(data_hash)
        action_hash = data_hash.presence || []
        self.query_hash = action_hash
        self.advanced_query_hash = nil
        action_hash
      end

      # Check if filter hash is valid
      def valid_filter?(filter)
        filter['condition'].present? && filter['operator'].present? && filter['value'].present?
      end
    end
  end
end
