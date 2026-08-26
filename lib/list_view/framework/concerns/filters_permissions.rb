# frozen_string_literal: true

module ListView
  module Framework
    module Concerns
      # Permission and validation logic for ListView Framework
      module FiltersPermissions
        extend ActiveSupport::Concern

        private

        # Check if feature is enabled
        def require_feature
          return unless @entity_config.required_feature
          return if Account.current.features_included?(@entity_config.required_feature)

          render_request_error('Feature not enabled', 403)
        end

        # Check if user has required permissions
        # Permission hierarchy:
        # 1. Admin tasks users can always bypass (highest priority)
        # 2. For channel controllers: Skip ALL privilege checks (they use InternalServicesConcern which skips check_privilege)
        # 3. Entity config may specify a required_privilege (e.g., :view_journey_requests for journey_request)
        # 4. Default check: :view_journey_requests
        # - Regular API requests: Check admin_tasks -> check entity required_privilege -> check default :view_journey_requests
        # - Channel API requests: Check admin_tasks -> skip all other checks (channel controllers handle auth differently)
        def check_permissions
          # Admin tasks users can always bypass all permission checks
          return if current_user.privilege?(:admin_tasks)

          # For channel controllers: skip ALL privilege checks
          # Channel controllers use InternalServicesConcern which skips check_privilege and sets channel_api
          # Check controller inclusion first (set_channel_api runs after this, so RequestStore may not be set yet)
          # When delegating, callers may set RequestStore.store[:skip_listview_permission_check] = true
          # This allows customers to access via channel APIs (which handle auth via JWT/headers)
          return if RequestStore.store[:skip_listview_permission_check] == true

          # Check if entity config specifies a required privilege
          # For journey_request, this is :view_journey_requests
          if @entity_config.required_privilege
            return if current_user.privilege?(@entity_config.required_privilege)
          end

          # Default permission check for non-channel requests
          # This ensures regular API requests still require :view_journey_requests privilege
          return if current_user.privilege?(:view_journey_requests)

          access_denied
        end

        # Check if user can modify this filter
        def check_user_permission
          return if @item.is_a?(Hash) # Can't modify default filters
          return if @item.user_id == current_user.id || current_user.privilege?(:admin_tasks)

          render_request_error('You do not have permission to modify this filter', 403)
        end

        # Validate filter parameters
        def validate_params
          # Use cname (controller_name.singularize) for params key
          # Rails automatically wraps params under this key
          # Use to_unsafe_h to get the raw params without triggering permit validation
          raw_params = params[cname]
          return render_request_error('Missing filter parameters', 400) if raw_params.blank?

          # Convert to hash safely - use to_unsafe_h to avoid UnpermittedParameters
          filter_params_hash = if raw_params.respond_to?(:to_unsafe_h)
            raw_params.to_unsafe_h.deep_symbolize_keys
          else
            raw_params.to_h.deep_symbolize_keys
          end

          # Use generic validator
          validator = ListView::Framework::FilterValidator.new(
            filter_params_hash,
            @entity_config,
            action_name.to_sym
          )

          return if validator.valid?

          # Format errors for response
          error_messages = validator.errors.map do |field, messages|
            "#{field}: #{messages.join(', ')}"
          end

          render_request_error(error_messages.join('; '), 400)
        end
      end
    end
  end
end
