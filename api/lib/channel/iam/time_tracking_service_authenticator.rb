# frozen_string_literal: true

module Channel
  module Iam
    class TimeTrackingServiceAuthenticator < BaseAuthenticator
      include ::TimeTracking::RenderConcern

      class << self
        def path_feature_mapping
          @path_feature_mapping ||= {
            'default' => %i[timesheets]
          }.freeze
        end
      end

      def build_headers
        super.tap do |hsh|
          hsh['http_user_agent'] = ::Thread.current[:http_user_agent].to_s
        end
      end

      private

      def payload
        payload = {
          iat: ::Time.zone.now.to_i,
          exp: (::Time.now.to_i + ::AuthHelper.token_expiry_time),
          iss: 'fs-iam-service',
          product: AppConfig['app_name'].downcase,
          account_id: current_account.id.to_s,
          user_id: current_user.id.to_s,
          privileges: construct_privileges(current_user)
        }
        payload[:user] = agent_additional_fields(current_user) if current_user.agent?
        payload
      end

      def build_iam_jwt
        ::JWT.encode(payload, ::AuthHelper.get_iam_service_secret('time_tracking_service'))
      end

      def construct_privileges(user)
        ::TimeTracking::Privileges.for(user)
      end
    end
  end
end
