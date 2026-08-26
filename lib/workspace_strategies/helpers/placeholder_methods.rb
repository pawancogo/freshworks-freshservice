# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module PlaceholderMethods
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[resolve_pseudo_associations requester_name_key service_desk_name ws_service_desk_name service_desk_url client_placeholders asset_placeholders add_requested_for_placeholders? workspace_placeholders portal_url_placeholder skip_approval_placeholders? host resolve_template_metadata url_contact_view_placeholder public_url_contact_view_placeholder client_service_desk_name_placeholder add_department_head_placeholder?].freeze
      end

      private

      # In ITSM accounts, there are few customers who have created custom fields with name "client", in order to provide backward compatibility.
      # In MSP accounts, "client" and "contact" are used as alias for "workspace" & "requester", this is a collision.
      # Hence, it is resolved to the custom field in ITSM and to workspace or requester associations in MSP. ref: FS-280558
      def itsm_resolve_pseudo_associations(drop_object, field_name)
        drop_object.before_method(field_name)
      end

      def msp_resolve_pseudo_associations(ticket_drop, field_name)
        @association_mapping ||= { contact: :requester, client: :workspace }
        ticket_drop.public_send(@association_mapping[field_name])
      end

      def itsm_requester_name_key
        @itsm_requester_name_key ||= 'requester'.freeze
      end

      def msp_requester_name_key
        @msp_requester_name_key ||= 'contact'.freeze
      end

      def itsm_service_desk_name(entity: nil, recipient: nil)
        ::Account.current.portal_name
      end

      def msp_service_desk_name(entity: nil, recipient: nil)
        workspace = recipient&.agent? ? recipient.member_workspaces.first : entity.try(:workspace)
        workspace&.portal&.name || ::Account.current.portal_name
      end

      def itsm_ws_service_desk_name(_entity)
        {}
      end

      def msp_ws_service_desk_name(entity)
        workspace = entity.try(:workspace)
        {"client_service_desk_name" => workspace&.portal&.name || ::Account.current.portal_name}
      end

      def itsm_service_desk_url(act_on)
        act_on.account.full_domain
      end

      def msp_service_desk_url(act_on)
        act_on.requester.member_workspaces&.first&.portal&.host || ''
      end

      def itsm_client_placeholders(_module_name)
        {}
      end

      def msp_client_placeholders(module_name)
        {
          client_fields: [
            ["{{#{module_name}.client.id}}", CustomTranslate.by_strategy('admin.placeholders.workspace_id'), '', 'workspace_id', { field_type: 'number' }],
            ["{{#{module_name}.client.name}}", CustomTranslate.by_strategy('problem_fields.fields.workspace'), '', 'workspace_name', { field_type: 'text' }]
          ]
        }
      end

      def itsm_asset_placeholders(module_type)
        return [] unless ::Account.current.ham_enabled?
        if Account.current.itam_powered_from_device42?
          [
            ["{{#{module_type}.associated_inventory_asset_ids}}", I18n.t('itil.email_notifications.placeholders.associated_inventory_asset_ids'), I18n.t('itil.email_notifications.placeholders.associated_inventory_asset_ids'), 'associated_inventory_asset_ids'],
            ["{{#{module_type}.associated_inventory_asset_names}}", I18n.t('itil.email_notifications.placeholders.associated_inventory_asset_names'), I18n.t('itil.email_notifications.placeholders.associated_inventory_asset_names'), 'associated_inventory_asset_names'],
            ["{{#{module_type}.associated_inventory_device_ids}}", I18n.t('itil.email_notifications.placeholders.associated_inventory_device_ids'), I18n.t('itil.email_notifications.placeholders.associated_inventory_device_ids'), 'associated_inventory_device_ids'],
            ["{{#{module_type}.associated_inventory_device_names}}", I18n.t('itil.email_notifications.placeholders.associated_inventory_device_names'), I18n.t('itil.email_notifications.placeholders.associated_inventory_device_names'), 'associated_inventory_device_names'],
            ["{{#{module_type}.associated_inventory_resource_ids}}", I18n.t('itil.email_notifications.placeholders.associated_inventory_resource_ids'), I18n.t('itil.email_notifications.placeholders.associated_inventory_resource_ids'), 'associated_inventory_resource_ids'],
            ["{{#{module_type}.associated_inventory_resource_names}}", I18n.t('itil.email_notifications.placeholders.associated_inventory_resource_names'), I18n.t('itil.email_notifications.placeholders.associated_inventory_resource_names'), 'associated_inventory_resource_names'],
            ["{{#{module_type}.associated_business_service_ids}}", I18n.t('itil.email_notifications.placeholders.associated_business_service_ids'), I18n.t('itil.email_notifications.placeholders.associated_business_service_ids'), 'associated_business_service_ids'],
            ["{{#{module_type}.associated_business_service_names}}", I18n.t('itil.email_notifications.placeholders.associated_business_service_names'), I18n.t('itil.email_notifications.placeholders.associated_business_service_names'), 'associated_business_service_names']
          ]
        else
          [
            ["{{#{module_type}.associated_asset_ids}}", I18n.t('itil.email_notifications.placeholders.associated_asset_ids'), I18n.t('itil.email_notifications.placeholders.associated_asset_ids'), 'associated_asset_ids', { field_type: 'text' }],
            ["{{#{module_type}.associated_asset_names}}", I18n.t('itil.email_notifications.placeholders.associated_asset_names'), I18n.t('itil.email_notifications.placeholders.associated_asset_names'), 'associated_asset_names', { field_type: 'text' }]
          ]
        end
      end

      def msp_asset_placeholders(_module_type)
        []
      end

      def itsm_add_requested_for_placeholders?
        true
      end

      def msp_add_requested_for_placeholders?
        Account.current.features_included?(:service_catalog)
      end

      def itsm_workspace_placeholders(module_name)
        return [] unless ::Workspace.multi_workspace_mode?
        nested_vals = [["{{#{module_name}.workspace.id}}", I18n.t('admin.placeholders.workspace_id'), '', 'workspace_id', { field_type: 'number' }]]
        ["{{#{module_name}.workspace.name}}", I18n.t('problem_fields.fields.workspace'), '', 'workspace_name', {nested: nested_vals, field_type: 'text'}]
      end

      def msp_workspace_placeholders(_module_name)
        []
      end

      def itsm_portal_url_placeholder(module_name)
        [["{{#{module_name}.portal_url}}", I18n.t('dispatch.ticket_portal_url'),  I18n.t('dispatch.ticket_portal_url_note'), 'ticket_portal_url', { field_type: 'text' }]]
      end

      def msp_portal_url_placeholder(_module_name)
        []
      end

      def itsm_skip_approval_placeholders?
        false
      end

      def msp_skip_approval_placeholders?
        !Account.current.features_included?(:service_catalog)
      end

      def itsm_host(source, recipient_host)
        return recipient_host if recipient_host && Account.current&.multiple_portals_itsm_enabled?
        source.account.host
      end

      def msp_host(source, recipient_host)
        # fix for tickets client not mapped to any portal. so the ticket url is missing in email notification.
        # hence handled with msp client portal host as fallback
        return recipient_host if recipient_host
        source.workspace&.portal&.host || ::Account.current.full_domain
      end

      def itsm_resolve_template_metadata(recipient_user = nil, workspace: nil, resolution_type: nil, requester: nil, source_portal: nil, entity: nil)
        return {} if !Account.current&.multiple_portals_itsm_enabled? || Account.current.portals.count == 1 || resolution_type.blank?

        if workspace.blank?
          workspace = entity.try(:workspace)
          workspace = entity if entity.class.name == 'Workspace'
        end
        resolved_resolution_type = resolution_type || :workspace
        resolved_portal = resolve_notification_portal(recipient: recipient_user,
                                                      resolution_type: resolved_resolution_type,
                                                      workspace: workspace,
                                                      requester: requester,
                                                      source_portal: source_portal)
        Rails.logger.info("Resolved portal for recipient_user: #{recipient_user&.id} resolution_type: #{resolved_resolution_type} workspace: #{workspace.try(:display_id)} requester: #{requester&.id} source_portal: #{source_portal&.id} is: #{resolved_portal&.id}")
        {
          registers: {
            recipient_host: resolved_portal&.host,
            resolved_portal: resolved_portal,
            host_protocol: resolved_portal&.url_protocol
          }
        }
      end

      def resolve_notification_portal(recipient:, resolution_type:, workspace:, requester:, source_portal:)
        ::Email::PortalResolver.resolve(recipient: recipient,
                                        resolution_type: resolution_type,
                                        workspace: workspace,
                                        requester: requester,
                                        source_portal: source_portal)
      end

      def msp_resolve_template_metadata(recipient_user = nil, **_options)
        {
          registers: {
            recipient_host: recipient_user&.member_workspaces&.first&.portal&.host || ''
          }
        }
      end

      def itsm_url_contact_view_placeholder; end

      def msp_url_contact_view_placeholder
        [['{{ticket.url_contact_view}}', I18n.t('dispatch.ticket_url_contact_view'),  '', 'ticket_url_contact_view', {field_type: 'text'}]]
      end

      def itsm_public_url_contact_view_placeholder; end

      def msp_public_url_contact_view_placeholder
        [['{{ticket.public_url_contact_view}}', I18n.t('dispatch.ticket_public_url_contact_view'),  '', 'ticket_public_url_contact_view', { field_type: 'text' }]]
      end

      def itsm_client_service_desk_name_placeholder; end

      def msp_client_service_desk_name_placeholder
        [['{{client_service_desk_name}}', I18n.t('dispatch.client_service_desk_name'),  '', 'client_service_desk_name', { field_type: 'text' }]]
      end

      def itsm_add_department_head_placeholder?
        true
      end

      def msp_add_department_head_placeholder?
        false
      end
    end
  end
end
