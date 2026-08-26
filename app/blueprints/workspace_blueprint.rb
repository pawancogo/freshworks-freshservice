# frozen_string_literal: true
class WorkspaceBlueprint < ApplicationBlueprint
  view :basic do
    fields :name, :description, :primary, :preferences, :created_at, :restricted
  end

  view :central_skeleton do
    fields :name, :description, :primary, :preferences, :id, :display_id, :state, :template_type,  :created_at, :updated_at, :restricted, :state_name, :email_domains
    field :state, name: :status
    field :logo_url_low_res, name: :workspace_logo
    field :human_display_id
    field(:workspace_type) { |ws| ws.display_type }
    field(:sandbox_account) { |_ws| Account.current.im_sandbox? || false }
    association :workspace_strategy, blueprint: ::WorkspaceStrategyBlueprint, view: :client_details_central_skeleton, name: :metadata
    # Cross verify back filling workspace association
  end

  view :api_v2 do
    # Randomly the workspace display_id is overriden by id by the basic of ApplicationBlueprint so instead including basic view directly included fields here
    fields :name, :description, :primary, :preferences, :created_at, :restricted, :api_name
    field :display_id, name: :id
    # the following caches will not scale for large number of workspaces
    # as in msp we have 1000s of workspaces.
    field :workspace_logo do |ws, _|
      cache = Account.current.ws_logo_from_cache
      cache.key?(ws.display_id) ? cache.dig(ws.display_id, :workspace_logo) : ws.logo_url
    end
    field :agent_ids do |ws, _|
      Account.current.ws_agents_map_from_cache[ws.display_id] || ws.agent_ids
    end
    field :restricted
    field :state_name, name: :state
    field :template_type_name, name: :template_type
    field :email_domains
    field :deletable_workspace?, name: :deletable_workspace
    field :publishable_workspace?, name: :publishable_workspace
    field :business_workspace?, name: :business_workspace
  end

  view :private_api do
    include_view :api_v2
    association :managers, blueprint: AgentBlueprint, view: :basic_info, name: :managers, if: ->(_object, options) { options[:include_managers] } do |ws|
      ws.managers.filter_map(&:agent)
    end
    field :favourite_workspace?, name: :favourite
    field :approval_pending?, name: :approval_required
    field :support_portals, account_mode: :itsm, if: ->(_field_name, _workspace, _options) { Account.current.esm_multiple_portals_itsm? && _options[:include_support_portals] } do |ws, _opts|
      portal_ids = ws.portal_ids_with_global_mapping
      next [] if portal_ids.blank?

      portals = ::Portal.where(id: portal_ids).includes(:logo).order(:name)

      # For each portal, check if it is mapped ONLY to this workspace (no other workspace mappings)
      portal_ws_map = ::WorkspaceSharedSetting
        .where(setting_type_id: ::WorkspaceSharedSetting::SETTING_MODEL_MAP[::Portal], setting_id: portal_ids)
        .pluck(:setting_id, :workspace_id)
        .group_by(&:first)
        .transform_values { |entries| entries.map(&:last) }

      portals.map do |portal|
        ws_ids = portal_ws_map[portal.id] || []
        PortalBlueprint.render_as_hash(portal, view: :workspace_view,
          mapped_only_to_this_workspace: ws_ids == [ws.display_id])
      end
    end
    field :support_portal_ids, account_mode: :itsm, if: ->(_field_name, _workspace, _options) { Account.current.esm_multiple_portals_itsm? && _options[:include_support_portals] } do |ws, _opts|
      ws.portal_ids_with_global_mapping
    end
  end

  view :api_association do
    fields :name, :logo_id
    field :display_id, name: :id
    field :logo_url, name: :workspace_logo
  end

  view :central_heavy_fields do
    include_view :basic
    field :custom_field_hash_v2, name: :custom_fields, account_mode: :msp
    field :custom_dropdown_fields, account_mode: :msp
  end

  view :workspace_association do
    field :display_id, name: :id
    fields :name, :logo_id, :logo_icon
    field :logo_url, name: :workspace_logo
    field :state
  end

  view :legacy_workspace_dropdown do
    fields :name, :preferences
    field :display_id, name: :id
    field :logo_url, name: :workspace_logo
  end

  view :support_v2_choice do
    fields :name
    field :display_id, name: :id
    field :ws_option_data_attrs, name: :logo_attributes
    field :state_name, name: :state
  end

  view :eob_eof_workspace_dropdown do
    fields :name, :display_id
    field :ws_option_data_attrs, name: :logo_attributes
  end

  view :workspace_logo_meta do # cached object is passed here.
    field :display_id, name: :id
    fields :logo_id, :workspace_logo, :name
  end

  view :public_api_v2 do
    field :display_id, name: :id
    fields :name, :description, :primary
    field :template_type_name, name: :template_name
    field :state_name, name: :state
    field :type do |ws, _|
      ws.display_type
    end
    fields :restricted, :created_at, :updated_at
    association :workspace_strategy, blueprint: WorkspaceStrategyBlueprint, view: :public_api_v2, name: :metadata, account_mode: :msp
    field :id, name: :primary_id
  end

  # Remove this view and unify with private_api
  view :api_client do
    field :display_id, name: :id
    fields :name, :description
    field :state_name, name: :state
    field :logo_url, name: :workspace_logo do |ws, options|
      # Use logo resolution for list context, full resolution for view context
      (options[:context] == 'list') ? ws.workspace_logo_url_low_res_from_cache : ws.workspace_logo_url_from_cache
    end
    field :agent_ids do |_ws, _|
      []  # Sending this as empty for Ember store to avoid inconsistencies
    end
    fields :restricted, :created_at, :updated_at, :created_by
    field :created_by_name do |obj, _options|
      obj.creator&.deactivated_name
    end
    field :preferences
    association :workspace_strategy, blueprint: WorkspaceStrategyBlueprint, view: :view_client_details, name: :metadata
  end

  view :config_export do
    fields :name, :description, :primary, :restricted, :state, :template_type, :preferences
    association :workspace_logo, blueprint: Helpdesk::AttachmentBlueprint, view: :export
    field(:leaders) { |workspace| workspace.leaders.map(&:api_name) }
  end

  view :choices do
    field :display_id, name: :id
    field :name, name: :value
  end

  view :autocomplete do
    field :display_id, name: :id
    fields :name, :logo_url
    field :state_name, name: :state
  end

  view :service_item_applicable_workspaces do
    field :display_id, name: :id
    fields :name
    field :state_name, name: :state
    field :logo_url, name: :workspace_logo
    field :logo_id
    field :logo_icon
  end

  view :email_settings do
    field(:agent_access_changed) { |workspace| workspace.agent_access_changed? }
    field(:contact_access_changed) { |workspace| workspace.contact_access_changed? }
    field(:agent_access_removed) { |workspace| workspace.agent_access_removed? }
    field(:contact_access_removed) { |workspace| workspace.contact_access_removed? }
  end

  view :workspace_portal_view do
    include_view :private_api
    field :portal_email_settings, name: :email_settings
  end

  view :basic_info do
    fields :name, :description, :primary, :preferences, :created_at, :restricted, :display_id, :id
  end

  view :channel_api_workflow_workspace do
    include_view :basic_info
    fields :state, :display_id, :template_type
    field :deletable_workspace?, name: :deletable_workspace
    field :publishable_workspace?, name: :publishable_workspace
    field :business_workspace?, name: :business_workspace
  end

  view :risk_threshold do
    field(:change_risk_mapping) { |ws| ws.preferences[:change_risk_mapping] || Workspace::Constants::DEFAULT_CHANGE_RISK_MAPPING }
  end
end
