# frozen_string_literal: true

module Ams
  class Authenticator < ::Channel::Iam::BaseAuthenticator
    class << self
      def path_feature_mapping
        @path_feature_mapping ||= {
          '/api/_/ams/alert_intelligence' => %i[alert_management display_alert_intelligence],
          '/api/_/ams/alert_intelligence/toggle' => %i[alert_management display_alert_intelligence],
          'default' => %i[alert_management]
        }.freeze
      end
    end

    def build_headers
      super.tap do |hsh|
        hsh['host'] = full_domain
        hsh['X-FW-PRODUCT-ACCOUNT-ID'] = current_account.id
        # workspace_id is required for integration and alert_rule crud operations (admin_modules),
        # and not required for alert & alerts_notes operations (transactional data) because the ams alerts controller
        # relies on the alert's workspace_id instead of the workspace_id in the header
        # user_privileged_workspace_ids is required for alerts - search filter and bulk action calls
        hsh['X-ENV-WORKSPACE-ID'] = workspace_id.to_s unless account_context?
      end
    end

    def admin_module?
      !account_context?
    end

    private

    # this method is used for search filter and autocomplete endpoints, So that
    # search can be confined to the workspace that the user has access to.
    def user_privileged_workspace_ids(privilege = :view_alerts)
      current_user.user_workspace_display_ids_for_privileges(Array(privilege), true)
    end

    def build_iam_jwt
      JWT.encode(payload, AuthHelper.get_service_secret('ams'))
    end

    def payload
      {
        iss: 'fs-iam-service',
        exp: (Time.now.to_i + AuthHelper.token_expiry_time),
        iat: Time.zone.now.to_i,
        privileges: construct_ams_privilege(current_user),
        user_id: current_user.id.to_s,
        user_name: current_user.name
      }
    end

    def ams_config
      # First ams config is picked, since secret, url and domain are common for all ams configs in an account
      @config ||= Ams.account_config.config
    end

    def full_domain
      ams_config[:url]
    end

    def construct_ams_privilege(user)
      Privileges.for(user)
    end

    def account_context?
      Constants::ACCOUNT_CONTEXT_ROUTES_PATH.include?(path)
    end
  end
end
