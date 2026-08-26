# frozen_string_literal: true

module ListView
  module Controllers
    # Base controller for personalized columns views
    # Auto-generated entity controllers inherit from this
    class PersonalisedColumnsViewsController < ::PersonalisedColumnsViewsController
      include ListView::Framework::Concerns::VersionAccess
      include Helpdesk::Utils::LocaleMethods

      skip_before_action :verify_authenticity_token
      before_action :api_set_locale
      before_action :load_entity_config, prepend: true  # Must run BEFORE parent controller's before_actions
      before_action :check_version_access  # Check temp feature flags (e.g., esm_jr_contextual_fields, esm_jnys_activity_list)
      before_action :require_feature
      # Note: Permission check handled by parent controller's check_privilege -> allowed_to_access?
      before_action :load_personalised_columns, only: [:show, :save]
      before_action :sanitize_view_pref_params, only: [:set_view_preference]

      def show
        render_fields
      end

      def save
        return unless sanitize_columns

        build_view(params[:columns])

        if @personalised_columns_view.save
          render_fields
        else
          render_custom_errors(@personalised_columns_view)
        end
      end

      def set_view_preference
        current_user.send("#{@entity_config.ui_preference_field}=", @preference)
        current_user.save(validate: false)
        head :no_content
      end

      private

      def sanitize_view_pref_params
        @preference = params.delete(:view_preference)&.to_sym
        return if @entity_config.view_preferences.include?(@preference)

        render_request_error("Invalid view preference", 400)
      end

      # Abstract method - must be implemented by subclass
      def infer_entity_from_controller
        raise NotImplementedError, 'Subclass must implement infer_entity_from_controller'
      end

      # Load entity configuration
      def load_entity_config
        entity_key = infer_entity_from_controller
        @entity_config = ListView::Framework::EntityRegistry.get_config(entity_key)
      end

      # Entity name for associations (without module prefix)
      # e.g., 'journeys.journey_request' → 'journey_request'
      def cname
        @entity_config.entity_name.split('.').last
      end

      # Load personalized columns
      def load_personalised_columns
        scope = current_user.safe_send("#{cname}_personalised_columns_view").in_workspace(workspace_context_with_fallback)
        @personalised_columns_view = scope.where(user_id: current_user.id).first
      end

      # Get workspace context with proper fallback when workspace_id is not passed
      # Matches FE logic: multi-workspace mode uses GLOBAL, single-workspace uses PRIMARY
      def workspace_context_with_fallback
        # If workspace_id is explicitly passed, use current_context (which uses it)
        return current_context if params[:workspace_id].present?

        # Fallback: match FE logic based on workspace mode
        default_workspace_id = if Workspace.multi_workspace_mode?
          Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        else
          Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
        end

        Account.current.workspaces_from_cache_by_display_ids[default_workspace_id]
      end

      # Fetch all fields including personalized settings
      def fetch_all_fields
        @header_fields = []
        @selected_columns, @frozen_columns =
          if @personalised_columns_view.present?
            data_set = @personalised_columns_view.data_set
            # DON'T symbolize_keys! - column names in config are strings, saved data has string keys
            [data_set['columns'], data_set['frozen_columns']]
          else
            [{}, nil]
          end

        @header_fields.concat(default_table_ui_columns.map(&:deep_dup))
        fetch_position_and_selected if @personalised_columns_view
      end

      # Default columns from entity config
      def default_table_ui_columns
        @entity_config.default_columns
      end

      def sanitize_columns
        return false if params[:columns].blank?
        fixed_fields = default_table_ui_columns.filter_map { |c| c[:name].to_s if c[:fixed] }
        column_keys = params[:columns].keys
        fixed_fields.each do |required|
          return false unless column_keys.include?(required)
        end
        true
      end

      # Override parent's build_view to set filter_type_id
      # CRITICAL: has_many association scopes only apply for reading (SELECT), not writing (INSERT)
      # We must explicitly set filter_type_id when creating new records, otherwise:
      # - The record is saved with filter_type_id=NULL (or default 0)
      # - Subsequent GET requests use the scoped association (filter_type_id=15 for journey_request)
      # - The record isn't found, so user sees default columns instead of saved preferences
      def build_view(col_data)
        data_set = { columns: col_data }
        data_set[:frozen_columns] = params[:frozen_columns] if params[:frozen_columns]
        data_set[:sort] = params[:sort] if params[:sort]

        unless @personalised_columns_view
          @personalised_columns_view = current_user.safe_send("#{cname}_personalised_columns_view").new
          @personalised_columns_view.data_set = data_set

          # Use workspace_context_with_fallback for consistent workspace handling
          ws_context = workspace_context_with_fallback
          @personalised_columns_view.workspace_id = ws_context.display_id if ws_context.is_a?(Workspace)

          # Set filter_type_id based on entity config
          # This is required because has_many scopes only apply for SELECT, not INSERT
          @personalised_columns_view.filter_type_id = filter_type_id_for_entity
        else
          @personalised_columns_view.assign_attributes({ data_set: data_set })
        end
      end

      # Get the filter_type_id for the current entity
      # Maps entity names to their FILTER_TYPE constants
      def filter_type_id_for_entity
        case cname
        when 'journey_request'
          ::Itil::ApiItilConstants::FILTER_TYPE[:default_journey_request_filter]
        when 'journey_request_activity'
          ::Itil::ApiItilConstants::FILTER_TYPE[:default_journey_request_activity_filter]
        else
          # For other entities, check if they have a FILTER_TYPE constant defined
          # Default to 0 if not found (matches DB default)
          0
        end
      end

      def personalised_column_view_name
        # Generate view name dynamically from entity name
        # e.g., 'journey_request' → :journey_request_table_ui_headers
        # e.g., 'journey_request_activity' → :journey_request_activity_table_ui_headers
        "#{cname.tr('.', '_')}_table_ui_headers".to_sym
      end

      def render_fields
        fetch_all_fields
        render_view(PersonalisedColumnsViewBlueprint, @header_fields, 200, view: personalised_column_view_name, root: :headers)
      end

      def ember_view?
        true
      end

      # Enrich header fields with position and selected/frozen from personalized view
      # This method is required to set correct position values from user's saved preferences
      def fetch_position_and_selected
        @header_fields.map! do |column|
          position = @selected_columns[column[:name]]
          column[:position] = position
          column[:selected] = (column[:fixed] || !!position)
          column[:frozen] = frozen?(column[:name])
          column
        end
      end

      # Check if a column is frozen
      def frozen?(column_name)
        return false unless @frozen_columns
        # column_name is a string from config, @frozen_columns has strings from saved data
        @frozen_columns.include?(column_name) || @frozen_columns.include?(column_name.to_s)
      end

      # Check if feature is enabled
      def require_feature
        return unless @entity_config.required_feature
        return if Account.current.features_included?(@entity_config.required_feature)

        render_request_error('Feature not enabled', 403)
      end

      # Called by ApiApplicationController#check_privilege
      # Must return true/false to allow/deny access
      def allowed_to_access?
        # Admins always have access
        return true if current_user&.privilege?(:admin_tasks)

        # If entity defines a required privilege, check it
        return current_user&.privilege?(@entity_config.required_privilege) if @entity_config&.required_privilege

        # No specific privilege required - allow access for agents
        true
      end
    end
  end
end
