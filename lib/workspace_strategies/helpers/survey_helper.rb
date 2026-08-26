# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module SurveyHelper
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[placeholder_data seed_workspace_id default_survey_name survey_info_message default_trigger_name portal favicon_url].freeze
      end

      def msp_seed_workspace_id
        ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      end

      def itsm_seed_workspace_id
        ::Workspace.primary_workspace_display_id
      end

      def itsm_portal
        ::Portal.current || ::Account.current.main_portal_from_cache
      end

      def msp_portal
        ::Workspace.current.portal || ::Account.current.main_portal_from_cache
      end

      def itsm_favicon_url
        ::Account.current.main_portal.favicon_url_from_cache
      end

      def msp_favicon_url
        portal = ::Workspace.current.portal || ::Account.current.main_portal_from_cache
        portal.favicon_url_from_cache
      end

      def itsm_default_survey_name
        "Default Employee Satisfaction Survey #{::Workspace.current.name}"
      end

      def msp_default_survey_name
        @msp_default_survey_name ||= 'Satisfaction Survey'
      end

      def itsm_survey_info_message
        @itsm_survey_info_message ||= 'Thank you for your time. This survey should take under a minute to complete.'
      end

      def msp_survey_info_message
        @msp_survey_info_message ||= 'A quick survey sent to clients after ticket closure to measure satisfaction and gather feedback'
      end

      def itsm_placeholder_data(placeholders, ticket_fields_placeholders)
        { tickets: placeholders[:tickets], ticket_fields: ticket_fields_placeholders, service_item: placeholders[:service_item], helpdesk: placeholders[:helpdesk], requester: placeholders[:requester] }
      end

      def msp_placeholder_data(placeholders, ticket_fields_placeholders)
        { tickets: placeholders[:tickets], ticket_fields: ticket_fields_placeholders, client_fields: placeholders[:client_fields], service_item: placeholders[:service_item], helpdesk: placeholders[:helpdesk], contact: placeholders[:contact] }
      end

      def msp_default_trigger_name
        @msp_default_trigger_name ||= 'Ticket is Resolved'
      end

      def itsm_default_trigger_name
        "Default Employee Satisfaction Trigger #{::Workspace.current.name}"
      end
    end
  end
end
