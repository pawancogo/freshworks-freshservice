# frozen_string_literal: true
module Workato
  module Channel
    class TenantsController < Workato::TenantsController
      include ::Channel::Internal::InternalServicesConcern

      DEVOPS_APP_NAME = 'devops'
      private_constant :DEVOPS_APP_NAME

      private

      def feature_name
        [:itil_modules, :devops_platform]
      end

      def set_app_name
        @app_name = DEVOPS_APP_NAME
      end
    end
  end
end
