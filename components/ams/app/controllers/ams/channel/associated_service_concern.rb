# frozen_string_literal: true

module Ams
  module Channel
    module AssociatedServiceConcern
      extend ActiveSupport::Concern

      included do
        skip_before_action :check_ams_config, :set_current_workspace, :check_user_workspace, raise: false
        # Inherits `before_action :validate_filter_params` from ::ApiApplicationController, which
        # runs that callback only for #index. Our #index is a custom member route; it uses
        # route default `type` (not in ApiConstants::DEFAULT_INDEX_FIELDS) and does not use FilterValidation.
        skip_before_action :validate_filter_params, raise: false
        before_action :validate_itam_powered_from_device42, prepend: true
        before_action :set_current_user
      end

      private

      def validate_itam_powered_from_device42
        log_and_render_404 unless Account.current.itam_powered_from_device42?
      end

      # Align with TicketsController: Device42 JWT uses User.current
      # (see Itam::AuthGateway::Device42Core::JwtHelper).
      def set_current_user
        current_account.system_user_from_cache.make_current
      end

      def render_associated_services_result(result)
        case result.status
        when 404
          return log_and_render_404
        when 500
          return render_base_error(
            :internal_error,
            500,
            { prepend_msg: 'Failed to fetch associated services from Device42. ' }
          )
        else
          render_data(result.payload, status: result.status)
        end
      end
    end
  end
end
