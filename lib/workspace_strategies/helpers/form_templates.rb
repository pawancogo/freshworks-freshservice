# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module FormTemplates
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[form_templates_tab_view? user_accessible_ws_ids].freeze
      end

      # this will not render the tab view for ITSM.
      def itsm_form_templates_tab_view?
        false
      end

      # flag to list global and client form templates in respective tabs in the UI only for MSP.
      def msp_form_templates_tab_view?
        true
      end

      def itsm_user_accessible_ws_ids(user_accessible_ids)
        user_accessible_ids
      end

      def msp_user_accessible_ws_ids(user_accessible_ids)
        Account.current.msp_client_acl? ? [::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, *user_accessible_ids] : user_accessible_ids
      end
    end
  end
end
