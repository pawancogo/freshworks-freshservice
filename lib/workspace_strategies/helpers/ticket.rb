# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module Ticket
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[workspace_association_fields allowed_workspace_states portal assign_user_to_workspace? workspace_state_field portal_host ticket_workspace_id skip_field_nullification? nullify_department update_access_token? reset_workspace_context? requester_location_autocomplete? survey_results permissible_query_group_condition permissible_query_assigned_condition].freeze
      end

      def msp_workspace_association_fields
        @msp_workspace_association_fields ||= ::Ticket::ApiTicketConstants::TICKET_ASSOCIATION_WORKSPACE_FIELDS
      end

      def itsm_workspace_association_fields
        @itsm_workspace_association_fields ||= {}
      end

      def msp_allowed_workspace_states
        @msp_allowed_workspace_states ||= [::Workspace::WORKSPACE_STATE[:active], ::Workspace::WORKSPACE_STATE[:inactive]].freeze
      end

      def itsm_allowed_workspace_states
        @itsm_allowed_workspace_states ||= [::Workspace::WORKSPACE_STATE[:draft], ::Workspace::WORKSPACE_STATE[:active]].freeze
      end

      def itsm_workspace_state_field
        nil
      end

      def msp_workspace_state_field
        @msp_workspace_state_field ||= { label: I18n.t('export_data.fields.client_status'), value: 'workspace_state', selected: true }
      end

      def itsm_portal(ticket)
        ticket.department&.portal || Account.current.main_portal_from_cache
      end

      def msp_portal(ticket)
        ticket.workspace.portal || Client.msp_client_portal
      end

      def itsm_portal_host(ticket, _recipient_host)
        ticket.portal_host
      end

      def msp_portal_host(ticket, recipient_host)
        return recipient_host if recipient_host
        ticket.workspace&.portal&.host || ::Account.current.full_domain
      end

      def msp_assign_user_to_workspace?
        true
      end

      def itsm_assign_user_to_workspace?
        false
      end

      def itsm_ticket_workspace_id(workspace_id, is_ws_editable_in_portal)
        if !is_ws_editable_in_portal
          if ::Account.current.multiple_portals_itsm_enabled?
            ::Portal.current_or_main.first_mapped_ws_id
          else
            ::Workspace.fetch_accessible_workspace_ids.first.to_i
          end
        else
          workspace_id
        end
      end

      def msp_ticket_workspace_id(workspace_id, _is_ws_editable_in_portal)
        if workspace_id == ::Workspace::WORKSPACE_DISPLAY_ID_ZERO && ::User.current && (member_workspace_id = ::User.current.tagged_workspace_id).present?
          member_workspace_id
        else
          workspace_id
        end
      end

      def itsm_skip_field_nullification?(field)
        field.global_field? || field.field_type.eql?('custom_content')
      end

      def msp_skip_field_nullification?(field)
        field.global_field? && (
          field.is_a?(Helpdesk::NestedTicketField) ||
          !(field.matches_lookup_source?('locations') || field.matches_lookup_source?('departments') ||
            field.matches_lookup_source?('requesters') || field.matches_lookup_source?('all_users'))
        )
      end

      def itsm_nullify_department(_ticket)
        nil
      end

      def msp_nullify_department(ticket)
        ticket.department_id = nil
      end

      def itsm_update_access_token?(_ticket)
        false
      end

      def msp_update_access_token?(ticket)
        # Guard clause to prevent 500 errors in MSP mode when invalid workspace_id is provided
        # during ticket creation. The issue occurs because build_object runs after validate_params,
        # causing workspace_id assignment even when validation fails. When an invalid workspace_id
        # is assigned, the ticket.workspace association may return an Account object instead of a
        # Workspace object, leading to NoMethodError since Account doesn't have a portal method.
        # Workspace object is returned as account from app/models/workspace/utils.rb#current_workspace
        return false unless ticket.workspace.respond_to?(:portal)

        ticket.workspace.portal&.present?
      end

      def itsm_reset_workspace_context?(workspace_id:, ws_context:, item:)
        false
      end

      def msp_reset_workspace_context?(workspace_id:, ws_context:, item:)
        (ws_context.global? || workspace_id.nil?) && !item&.service_request?
      end

      def itsm_requester_location_autocomplete?
        false
      end

      def msp_requester_location_autocomplete?
        true
      end

      def msp_permissible_query_group_condition(ws_ids, gp_ids, user)
        if Account.current.msp_client_acl?
          ["((helpdesk_tickets.group_id in (?) OR ( helpdesk_tickets.group_id is NULL and helpdesk_tickets.responder_id = ?)) AND helpdesk_tickets.workspace_id in (?))", gp_ids, user.id, ws_ids]
        else
          itsm_permissible_query_group_condition(ws_ids, gp_ids, user)
        end
      end

      def itsm_permissible_query_group_condition(ws_ids, gp_ids, user)
        ["(helpdesk_tickets.group_id in (?) OR ( helpdesk_tickets.group_id is NULL and helpdesk_tickets.responder_id = ?) AND helpdesk_tickets.workspace_id in (?))", gp_ids, user.id, ws_ids]
      end

      def msp_permissible_query_assigned_condition(ws_ids, user)
        if Account.current.msp_client_acl?
          ["((helpdesk_tickets.responder_id = ? and (helpdesk_tickets.group_id is NULL or helpdesk_tickets.group_id in (?))) AND helpdesk_tickets.workspace_id in (?))",
             user.id, user.agent_groups.where(workspace_id: ws_ids).pluck(:group_id).insert(0, 0), ws_ids]
        else
          itsm_permissible_query_assigned_condition(ws_ids, user)
        end
      end

      def itsm_permissible_query_assigned_condition(ws_ids, user)
        ["(helpdesk_tickets.responder_id = ? and (helpdesk_tickets.group_id is NULL or helpdesk_tickets.group_id in (?)) AND helpdesk_tickets.workspace_id in (?))",
          user.id, user.agent_groups.where(workspace_id: ws_ids).pluck(:group_id).insert(0, 0), ws_ids]
      end

      def itsm_survey_results(ticket)
        ticket.survey_results
      end

      def msp_survey_results(ticket)
        Account.current.msp_client_acl? ? ticket.visible_survey_results : itsm_survey_results(ticket)
      end
    end
  end
end
