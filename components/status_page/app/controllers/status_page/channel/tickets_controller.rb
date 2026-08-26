# frozen_string_literal: true

module StatusPage
  module Channel
    class TicketsController < ::Ticket::TicketsController
      include ::Channel::Internal::InternalServicesConcern
      include WorkspaceValidator
      skip_before_action :handle_validation_errors, :after_load_object, :validate_params
      before_action :validate_workspace

      def update
        result = perform_update
        result ? head(:ok) : render_custom_errors
      end

      def skip_business_rule?
        true
      end

      private

      def perform_update
        if params[cname][:status_page_ref_id].blank?
          ModuleMappings::Deleter.call(source: @item)
        else
          # TODO: If status_page_ref_id is not blank, check how module_mapping needs to be updated
          @item.update(params[cname])
        end
      end

      def allowed_permit_action?
        action_name.eql?('update')
      end

      def accessible_permit_keys
        [:status_page_ref_id, :workspace_id]
      end

      def feature_name
        :status_page
      end
    end
  end
end
