# frozen_string_literal: true

module Channel
  module Iam
    class UserController < ApiApplicationController
      skip_before_action :load_object, :check_privilege
      around_replica_for(actions: %i[auth])

      # This controller is not exposed through any API as of today.
      # Plan is to expose this as /api/channel/iam/user in a generic manner for all API consumers
      def auth
        response.headers.merge!(response_headers)
        @response_data = body
        render '/response'
      end

      private

      def response_headers
        {}
      end

      def body
        { message: 'Authentication successful' }
      end
    end
  end
end
