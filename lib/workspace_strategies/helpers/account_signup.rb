# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module AccountSignup
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[selectable_features_list features_with_constraints secret_groups_feature_supported more_than_one_workspace cloud_type_identifier restore_ws_mode_account_settings msp_account? has_multiple_workspaces?].freeze
      end

      def itsm_selectable_features_list
        selectable_features = Account::SELECTABLE_FEATURES.select { |key, value| (value || (!value && Erm.enable_for_new_signups?(key, Account.current.mode, false))) }.keys
        # itam_mac_model_identifier is not present in ESM cloud but present in business workspaces, route_iq is not present in ESM cloud but enabled in signup for all accounts
        return selectable_features - AccountFeatures::IT_WORKSPACE_ONLY_FEATURES - [:itam_mac_model_identifier, :route_iq] if Account.current.esm_cloud_type?
        selectable_features
      end
      def msp_selectable_features_list
        Account::MSP_SELECTABLE_FEATURES.select { |key, value| (value || (!value && Erm.enable_for_new_signups?(key, Account.current.mode, false))) }.keys
      end

      def itsm_features_with_constraints(f_list:, msp_website_signup:, freshid_org_v2_enabled:)
        f_list << :msp_plugin if msp_website_signup
        f_list << :fr_project if freshid_org_v2_enabled
      end

      def msp_features_with_constraints(f_list:, msp_website_signup:, freshid_org_v2_enabled:)
        f_list
      end

      def itsm_secret_groups_feature_supported(secret_groups_enabled:)
        secret_groups_enabled
      end

      def msp_secret_groups_feature_supported(secret_groups_enabled:)
        true
      end

      def msp_more_than_one_workspace
        true
      end
      def itsm_more_than_one_workspace
        Account.current.more_than_one_workspace?
      end

      def msp_has_multiple_workspaces?
        msp_more_than_one_workspace
      end

      def itsm_has_multiple_workspaces?
        Account.current.workspaces_from_db.count > ::Workspace::MORE_THAN_ONE_WS_LENGTH
      end

      def itsm_restore_ws_mode_account_settings
        true
      end

      def msp_restore_ws_mode_account_settings
        false
      end

      def msp_cloud_type_identifier
        FRESH_ID_V2_CONFIG[:msp_cloud_type_identifier]
      end

      def itsm_cloud_type_identifier
        ::Subscription::CloudTypes.esm? ? Account::ESM_CLOUD_TYPE_IDENTIFIER : Account::ITSM_CLOUD_TYPE_IDENTIFIER
      end

      def msp_msp_account?
        true
      end

      def itsm_msp_account?
        false
      end
    end
  end
end
