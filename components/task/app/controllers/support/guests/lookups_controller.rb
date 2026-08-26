# frozen_string_literal: true

module Support
  module Guests
    class LookupsController < LookupFieldsController
      def require_user
        return if current_user
        return if %w(journey service_catalog).include?(params[:module]) && valid_token_in_referer?
        render json: { access_denied: true }, status: :unauthorized
      end

      def valid_token_in_referer?
        request.referer && request.referer.include?('/support/guests/journeys') && decode_jwt_token(request.referer.partition('token=').last)
      end
    end
  end
end
