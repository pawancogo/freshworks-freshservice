# frozen_string_literal: true

module ListView
  module Controllers
    # Base controller for entity filters
    # Auto-generated entity controllers inherit from this
    class FiltersController < Journeys::ApplicationController
      include ListView::Framework::Concerns::FiltersLoading
      include ListView::Framework::Concerns::FiltersPermissions
      include ListView::Framework::Concerns::FiltersTransformation
      include ListView::Framework::Concerns::FiltersStarring
      include ListView::Framework::Concerns::VersionAccess
      include Helpdesk::Utils::LocaleMethods

      # Configure wrap_parameters to include all filter fields including advanced_query_hash
      # This ensures Rails doesn't reject deeply nested structures during param wrapping
      wrap_parameters include: [:name, :order_by, :order_type, :per_page, :visibility, :group_id, :query_hash, :advanced_query_hash]

      around_replica_for(actions: %i[index show])
      before_action :api_set_locale
      before_action :load_entity_config, prepend: true  # Must run BEFORE parent controller's before_actions
      before_action :check_version_access  # Check if entity should be accessible based on feature flag
      before_action :require_feature
      before_action :check_permissions
      before_action :load_filters, only: :index
      before_action :load_object, only: %i[show update destroy star unstar]
      before_action :validate_params, only: %i[create update]
      before_action :check_user_permission, only: %i[update destroy]
      skip_before_action :verify_authenticity_token

      # Skip parent controller's param validation - we handle it ourselves
      # This prevents ApiApplicationController's permit_params from rejecting
      # deeply nested structures in advanced_query_hash
      skip_before_action :permit_params, raise: false

      # Skip parent controller's build_object/load_object - we handle these ourselves
      skip_before_action :before_load_object, raise: false
      skip_before_action :after_load_object, raise: false
      skip_before_action :before_build_object, raise: false
      skip_before_action :build_object, raise: false

      def index
        render '/response'
      end

      def create
        # Transform params to old format expected by deserialize_from_params
        transformed_params = transform_filter_params_for_deserialize

        # Use old deserialize pattern to handle serialized data column correctly
        @item = filter_class.deserialize_from_params(transformed_params)
        @item.visibility = transformed_params[:visibility]

        save_and_respond
      end

      def update
        # Transform params to old format expected by deserialize_from_params
        transformed_params = transform_filter_params_for_deserialize

        # Use old deserialize pattern to handle serialized data column correctly
        @item.deserialize_from_params(transformed_params)
        @item.visibility = transformed_params[:visibility]

        save_and_respond
      end

      def show
        load_response_data
        render '/response'
      end

      def destroy
        @item.destroy
        head :no_content
      end

      private

      # Abstract method - must be implemented by subclass
      def infer_entity_from_controller
        raise NotImplementedError, 'Subclass must implement infer_entity_from_controller'
      end

      # Load entity configuration
      def load_entity_config
        entity_key = infer_entity_from_controller
        @entity_config = ListView::Framework::EntityRegistry.get_config(entity_key)

        return unless @entity_config.nil?

        Rails.logger.error "[ListView] Entity config not found: #{entity_key}"
        raise "Entity config not found for: #{entity_key}"
      end

      # Get the filter scoper (account association)
      def scoper
        association = @entity_config.filter_association
        current_account.send(association)
      end
      # Get the filter class (e.g., Journeys::Filters::CustomJourneyRequestFilter)
      def filter_class
        scoper.klass
      end

      # Get the starred filter field name
      def starred_filter_field
        @entity_config.starred_filter_field
      end

      # Get current context (workspace/account)
      def current_context
        @current_context ||= Account.current
      end

      # Get workspace ID for scope
      def workspace_id_for_scope
        current_context.id
      end

      # Save and respond
      def save_and_respond
        if @item.save
          load_response_data
          render '/response'
        else
          render_custom_errors(@item)
        end
      end

      # Filter parameters
      # Supports both query_hash (basic) and advanced_query_hash (advanced) separately
      def filter_params
        # Use cname (controller_name.singularize) for params key
        # e.g., "journey_request_filter" for JourneyRequestFiltersController
        # Rails automatically wraps params under this key
        raw_params = params.require(cname.to_sym)

        # Handle null values for query_hash and advanced_query_hash
        # Rails strong params rejects null for array/hash types, so we need to handle it before permit
        null_handling = handle_null_query_hash_params(raw_params)
        raw_params = null_handling[:params]

        # Extract query_hash and advanced_query_hash BEFORE strong params
        # Both have complex nested structures that Rails strong params can't handle:
        # - query_hash: value can be scalar ("six_months"), array (["1","2"]), or hash ({from:,to:})
        #   Rails permit can't handle a field that accepts all three types
        # - advanced_query_hash: deeply nested all/any groupings
        query_hash_raw = extract_query_hash(raw_params)
        advanced_query_hash_raw = extract_advanced_query_hash(raw_params)

        permitted_fields = [
          :name,
          :order_by,
          :order_type,
          :per_page,
          :visibility,
          :group_id
        ]

        permitted = raw_params.except(:query_hash, :advanced_query_hash).permit(*permitted_fields)

        # Add back query_hash (extracted to support value as scalar, array, OR hash)
        # Use nil check (not .present?) so empty arrays are preserved
        permitted[:query_hash] = query_hash_raw unless query_hash_raw.nil?
        permitted[:query_hash] = nil if null_handling[:restore_query_hash]

        # Add back the advanced_query_hash (extracted to support deeply nested structures)
        permitted[:advanced_query_hash] = advanced_query_hash_raw unless advanced_query_hash_raw.nil?
        permitted[:advanced_query_hash] = nil if null_handling[:restore_advanced_query_hash]

        # Handle visibility
        visibility_hash = build_visibility_hash(permitted)

        permitted.except(:visibility, :group_id).merge(
          model_class_name: @entity_config.model_class_name,
          workspace_id: workspace_id_for_scope,
          user_id: current_user.id
        ).tap do |p|
          p[:visibility] = visibility_hash if visibility_hash.present?
        end
      end

      # Extract query_hash from raw params BEFORE strong params permit
      # This is needed because query_hash conditions can have value as:
      # - scalar string (e.g. "six_months" for with_in)
      # - array of strings (e.g. ["1", "2"] for is_in)
      # - array of hashes (e.g. [{id: "1", label: "..."}] for autocomplete is_in)
      # - hash (e.g. {"from"=>"...", "to"=>"..."} for is_between)
      # Rails strong params cannot handle a field that accepts all these types
      def extract_query_hash(raw_params)
        return nil unless raw_params.key?(:query_hash)

        qh = raw_params[:query_hash]
        return nil if qh.nil?

        # Convert ActionController::Parameters to regular Ruby objects
        if qh.is_a?(Array)
          qh.map { |item| item.respond_to?(:to_unsafe_h) ? item.to_unsafe_h : item }
        else
          qh.respond_to?(:to_unsafe_h) ? qh.to_unsafe_h : qh
        end
      end

      # Extract advanced_query_hash from raw params
      # This is needed because advanced_query_hash can have deeply nested structures
      # that Rails strong params can't handle with permit
      def extract_advanced_query_hash(raw_params)
        return nil unless raw_params.key?(:advanced_query_hash)

        adv_hash = raw_params[:advanced_query_hash]
        return nil if adv_hash.nil?

        # Convert to regular hash if ActionController::Parameters
        adv_hash.respond_to?(:to_unsafe_h) ? adv_hash.to_unsafe_h : adv_hash
      end

      # Build visibility hash from params
      def build_visibility_hash(permitted)
        return nil if permitted[:visibility].blank?

        visibility = permitted[:visibility].to_i
        group_id = permitted[:group_id]

        # Non-admins can only create private filters
        unless current_user.privilege?(:manage_agents)
          visibility = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
          group_id = nil
        end

        {
          visibility: visibility,
          user_id: current_user.id,
          group_id: group_id
        }
      end

      # Transform filter params for deserialize_from_params (old pattern)
      # Converts UI format keys to system format keys expected by deserialize
      # Supports both query_hash (basic) and advanced_query_hash (advanced) separately
      def transform_filter_params_for_deserialize
        base_params = filter_params

        # Transform query_hash or advanced_query_hash from UI format to DB format
        if base_params[:advanced_query_hash].present?
          base_params[:advanced_query_hash] = transform_query_hash_for_storage(
            base_params[:advanced_query_hash],
            advanced: true
          )
        elsif base_params[:query_hash].present?
          base_params[:query_hash] = transform_query_hash_for_storage(
            base_params[:query_hash],
            advanced: false
          )
        end

        # Map API param names to deserialize_from_params expected names
        # Old pattern: filter_name, data_hash, advanced_data_hash, wf_order, wf_order_type, wf_per_page, wf_model
        {
          filter_name: base_params[:name],
          data_hash: base_params[:query_hash],
          advanced_data_hash: base_params[:advanced_query_hash],
          wf_order: base_params[:order_by] || 'id',
          wf_order_type: base_params[:order_type] || 'desc',
          wf_per_page: base_params[:per_page] || 30,
          wf_model: @entity_config.model_class_name,  # Model class name for database storage
          entity_key: @entity_config.entity_name,     # Entity key for config lookup
          visibility: base_params[:visibility]
        }
      end

      # Transform query hash for storage (common logic)
      # @param query_hash [Array<Hash>, Hash] Query hash to transform
      # @param advanced [Boolean] Whether this is an advanced filter
      # @return [Array<Hash>, Hash] Transformed query hash in system format
      def transform_query_hash_for_storage(query_hash, advanced: false)
        transformer = ListView::Framework::QueryHashTransformer.new(
          query_hash,
          @entity_config,
          current_context,
          advanced
        )
        transformer.to_system_format
      end

      # Handle null values for query_hash and advanced_query_hash in strong parameters
      # Rails strong params rejects null for array/hash types, so we need to handle it before permit
      # @param raw_params [ActionController::Parameters] Raw parameters
      # @return [Hash] Hash with :params (modified params), :restore_query_hash, :restore_advanced_query_hash flags
      def handle_null_query_hash_params(raw_params)
        query_hash_is_null = raw_params.key?(:query_hash) && raw_params[:query_hash].nil?
        advanced_query_hash_is_null = raw_params.key?(:advanced_query_hash) && raw_params[:advanced_query_hash].nil?
        query_hash_present = raw_params[:query_hash].present?
        advanced_query_hash_present = raw_params[:advanced_query_hash].present?

        modified_params = raw_params

        # If query_hash is null and advanced_query_hash is present, remove query_hash from params before permit
        # This prevents Rails from raising UnpermittedParameters error
        modified_params = modified_params.except(:query_hash) if query_hash_is_null && advanced_query_hash_present

        # If advanced_query_hash is null and query_hash is present, remove advanced_query_hash from params before permit
        # This prevents Rails from raising UnpermittedParameters error
        modified_params = modified_params.except(:advanced_query_hash) if advanced_query_hash_is_null && query_hash_present

        {
          params: modified_params,
          restore_query_hash: query_hash_is_null && advanced_query_hash_present,
          restore_advanced_query_hash: advanced_query_hash_is_null && query_hash_present
        }
      end
    end
  end
end
