# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module AccountCommonMethods
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[default_friendly_email full_domain service_desk_name].freeze
      end

      def itsm_default_friendly_email
        Account.current.default_friendly_email
      end

      # this will handle both agents and contacts
      def msp_default_friendly_email
        ::User.current.member_workspaces.first&.default_friendly_email
      end

      def itsm_full_domain
        Account.current.full_domain
      end

      def msp_full_domain
        ::User.current.member_workspaces.first&.portal&.host
      end

      def itsm_service_desk_name(portal = nil)
        portal&.name || Account.current.portal_name
      end

      def msp_service_desk_name(portal = nil)
        portal&.name || ::User.current.member_workspaces.first&.portal&.name
      end
    end
  end
end
