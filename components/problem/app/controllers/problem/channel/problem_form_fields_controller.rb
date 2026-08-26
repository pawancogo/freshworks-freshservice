# frozen_string_literal: true

module Problem
  module Channel
    class ProblemFormFieldsController < Problem::ApplicationController
      include ::Channel::Internal::InternalServicesConcern
      include TpcrHelperMethods
      include DataVersion::ETag
      skip_before_action :load_object
      render_etag(action_entity_map: { api_form_fields: Itil::ProblemField.name })

      private

      def view_name
        :private_api_v2
      end

      # Overridden
      # can show workspace field only if multi workspace mode is enabled and the current context is global workspace.
      # @return [Boolean] true if multi workspace mode is enabled and the current context is global workspace.
      def can_show_ws_field?
        Workspace.multi_workspace_mode? && current_context.global_workspace?
      end

      # Overridden
      # to respond with etag.
      # @return [Boolean] true
      def can_respond_with_etag?
        true
      end

      # Overridden
      # to set the current workspace for the request and to check if the user has access to the workspace.
      # @return [Boolean] true
      def admin_module
        true
      end
    end
  end
end
