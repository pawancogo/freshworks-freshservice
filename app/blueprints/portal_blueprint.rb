# frozen_string_literal: true

class PortalBlueprint < ApplicationBlueprint
  view :versioning do
    fields :id, :host, :name
    field :try_it_out?, name: :try_it_out
    field :main_portal?, name: :main_portal
  end

  view :skeleton do
    fields :account_id, :portal_url, :main_portal, :name
    field :ssl_enabled?, name: :ssl_enabled
  end

  view :central_skeleton do
    include_view :skeleton
    fields :description, :language, :version_id, :preferences, :host
    field(:workspace_display_ids) { |portal| portal.workspaces.pluck(:display_id).sort }
    # Central / audit (same key as EmailNotificationBlueprint#workspace_id). Hardcoded until request workspace is wired.
    field(:workspace_id) { ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID }
  end

  view :central_associations do
    association :login_config, blueprint: Portal::LoginConfigBlueprint, view: :private_api, if: ->(portal, _options) { portal.login_config.present? }
  end

  view :workspace_view do
    fields :account_id, :main_portal, :name, :id, :description
    field :ssl_enabled?, name: :ssl_enabled
    field :workspaces_count, name: :workspaces_count, account_mode: :msp
    field :full_url, name: :portal_url
    field :logo do |portal, _|
      portal.logo&.attachment_url_for_api
    end
    field :mapped_only_to_this_workspace, account_mode: :itsm do |_portal, options|
      options[:mapped_only_to_this_workspace] || false
    end
  end

  view :private_api_view do
    fields :account_id, :main_portal, :name
    field :ssl_enabled?, name: :ssl_enabled
    field :portal_url do |portal|
      portal.full_url
    end
    fields :id, :preferences, :language, :version_id, :description
    field(:workspaces) { |portal| WorkspaceBlueprint.render_as_json(portal.workspaces.limit(1), view: :private_api) }
    field :workspaces_count, name: :workspaces_count
    field(:logo) { |portal| portal.logo&.attachment_url_for_api }
    field(:continue_customization) { |portal| portal.try_it_out? }
    field :portal_designer?, name: :portal_designer
  end

  view :private_api_view_msp do
    include_view :private_api_view
    fields :department_id
    field(:department) do |portal|
      portal.department ? Itil::DepartmentBlueprint.render_as_json(portal.department, view: :public_api) : nil
    end
    field(:workspace_ids) { |portal| portal.workspaces.limit(1).ids }
  end

  view :private_api_view_itsm do
    include_view :private_api_view
    field :portal_url do |portal|
      (Account.current.msp_enabled? || portal.portal_url) ? portal.full_url : nil
    end
    field(:workspaces) { |portal| WorkspaceBlueprint.render_as_json(portal.workspaces, view: :private_api) }
    field :login_config do |portal|
      portal.login_config.present? ? Portal::LoginConfigBlueprint.render_as_json(portal.login_config, view: :private_api) : {}
    end
    field :whitelisted_ip do |portal|
      portal.whitelisted_ip.present? ? WhitelistedIpBlueprint.render_as_json(portal.whitelisted_ip, view: :private_api) : {}
    end
    field :mapped_workspaces do |portal|
      portal.global_workspace_mapped? ? Portal::Constants::MAPPED_WORKSPACES_ALL : Portal::Constants::MAPPED_WORKSPACES_SPECIFIC
    end
    field(:workspace_display_ids) { |portal| portal.workspaces.pluck(:display_id) }
    field(:fav_icon) { |portal| portal.fav_icon&.attachment_url_for_api }
    field :configs do |portal|
      allowed_keys = [:signup_link, :anonymous_tickets, :open_solutions,
                      :auto_suggest_solutions, :portal_requester_search, :request_for_change,
                      :change_request_group_ids, :virtual_agent]
      portal.configs.slice(*allowed_keys)
    end
    field :auth_configs do |portal|
      next unless portal.account.freshid_org_v2_enabled?
      portal.get_module_data(portal.fetch_authconfig_from_org(portal)) || []
    end
    field(:ticket_form_mapped_ws, if: ->(_field, _options) { !Helpdesk::TicketField.show_ws_field? }) { |portal| portal.first_mapped_ws }
  end

  view :workspace_search do
    fields :id, :name
    field :full_url, name: :portal_url
    field :dedicated_client?, name: :dedicated_client
  end

  view :template_preference do
    field :name
    field :template_preferences do |portal|
      if portal.portal_designer? && portal.version_id
        portal.current_version.preferences
      else
        portal.template.preferences
      end
    end
  end
end
