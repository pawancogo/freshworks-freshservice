# frozen_string_literal: true

module Channel
  module Internal
    class EmailConfigsController < ApiEmailConfigsController
      include Channel::Internal::InternalServicesConcern

      before_action :validate_filter_params, only: %i[index show]
      before_action :sanitize_query_hash_params, :validate_query_hash_params, only: [:index], if: :query_hash_present?
      before_action :assign_query_params, only: [:index]

      def show
        render_view(EmailConfigBlueprint, @item, :ok, view: view, root: :email_config)
      end

      private

      # Legacy: when Redis CHANNEL_API_JWT_ENFORCED is off, force JWT for this controller.
      # When Redis is on, use base flow (channel_api? || channel_private_api?) with except_actions.
      def force_jwt_auth?
        return super if channel_api_jwt_enforced?

        true
      end

      def permitted_params
        return super if index?

        %i[id workspace_id]
      end

      def view
        :channel_api_index
      end
    end
  end
end
