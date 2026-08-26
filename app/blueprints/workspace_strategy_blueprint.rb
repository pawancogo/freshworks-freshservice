# frozen_string_literal: true
class WorkspaceStrategyBlueprint < ApplicationBlueprint
  view :view_client_details do
    include_view :public_api_v2
    field :support_portal do |obj, _opts|
      portal = obj.workspace&.portal
      portal ? PortalBlueprint.render_as_hash(portal, view: :workspace_view) : nil
    end
    field :support_portal_id, account_mode: :msp do |obj, _opts|
      obj.workspace.portal_id
    end
    association :location, blueprint: ::Cmdb::LocationBlueprint, view: :public_api_show
  end

  view :public_api_v2 do
    include_view :misc_msp_fields
    field :primary_contact do |strategy, _options|
      strategy.meta_data['primary_contact']&.slice('first_name', 'last_name', 'email', 'phone') || {}
    end
  end

  view :client_details_central_skeleton do
    include_view :misc_msp_fields # Temporarily duplicating the email_domains support_portals and custom_fields data. Will subsequently remove them after teams change structure accordingly
    field :support_portal_id, account_mode: :msp do |obj, _opts|
      obj.workspace.portal_id
    end
    include_view :central_misc_msp_fields
    association :primary_location, blueprint: ::Cmdb::LocationBlueprint, view: :requester_location_filter, name: :primary_location, if: ->(strategy, _options) { strategy.meta_data.present? }
    field :primary_contact, if: ->(strategy, _options) { strategy.meta_data.present? } do |strategy, _options|
      strategy.meta_data['primary_contact']&.slice('first_name', 'last_name', 'email', 'phone') || {}
    end
  end

  view :misc_msp_fields do
    field :email_domains, account_mode: :msp do |obj, _opts|
      obj.workspace.email_domains
    end
    field :custom_fields, account_mode: :msp do |obj, _opts|
      ws = obj.workspace
      ws.is_a?(Client) ? ws.custom_fields : {}
    end

  end

  view :central_misc_msp_fields do
    field :custom_dropdown_fields, account_mode: :msp do |obj, _opts|
      ws = obj.workspace
      ws.is_a?(Client) ? ws.custom_dropdown_fields : []
    end
  end
end
