# frozen_string_literal: true
# InternalServicesConcern is introduced for all internal FS micro services
# which are hosted outside of FS, but functionally integral part of FS,
# authenticated using existing JWT auth.

module Channel
  module Internal
    module InternalServicesConcern
      extend ActiveSupport::Concern

      class_methods do
        def assume_identity_before_action(options = {})
          before_action :set_assumed_user, options
        end
      end

      included do
        skip_before_action :check_day_pass_usage_with_user_time_zone, :check_privilege, raise: false
        before_action :set_channel_api
      end

      private

      def set_assumed_user
        Current.original_user = request.headers[Channel::Internal::DevopsChannelConstants::ORIGINAL_USER_HEADER]
      end

      def set_channel_api
        RequestStore.store[:channel_api] = true
      end

      def validate_fetch_params
        validate_ids_param
        validate_field_name_param
      end

      def validate_ids_param
        return render_error_and_return(:blank_ids, :bad_request) if params[:ids].blank?

        ids = params[:ids].split(',').map(&:strip)
        return render_error_and_return(:invalid_ids, :bad_request) if ids.any?(&:blank?)
        return render_error_and_return(:too_many_ids, :bad_request) if ids.size > 20
      end

      def validate_field_name_param
        valid_fields = %w[id display_id]
        return render_error_and_return(:invalid_field_name, :bad_request) if params[:field_name].blank? || !valid_fields.include?(params[:field_name])
      end

      def validate_member_filter_params
        member_filter_params = params.permit(*ApiConstants::DEFAULT_PARAMS, *ApiConstants::PAGINATE_FIELDS)
        @member_filter = MembersFilterValidation.new(member_filter_params, nil, true)
        render_errors(@member_filter.errors, @member_filter.error_options) unless @member_filter.valid?
      end
    end
  end
end
