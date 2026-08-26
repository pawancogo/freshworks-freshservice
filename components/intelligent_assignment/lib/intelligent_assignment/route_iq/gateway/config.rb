# frozen_string_literal: true
module IntelligentAssignment
  module RouteIq
    module Gateway
      class Config
        attr_reader :service_helpers, :app_name, :route_iq_config, :token_expiry_time, :current_account, :current_user

        def initialize
          @service_helpers = ServiceHelpers::ServiceClient
          @app_name = AppConfig['app_name']
          @route_iq_config = ROUTE_IQ_CONFIG
          @token_expiry_time = AuthHelper.token_expiry_time
          @current_account = Account.current
          @current_user = User.current
        end
      end
    end
  end
end
