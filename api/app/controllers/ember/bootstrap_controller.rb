# frozen_string_literal: true

module Ember
  class BootstrapController < ApiApplicationController
    include ModernUiApiConcern
    include ModernUiHelper
    include DataVersion::ETag
    include DataVersion::ControllerCaching

    # render_etag should only be after api_set_locale filter, since ETag is constructed using locale
    render_etag(action_entity_map: { agents_groups: AgentGroup.name })
    # let other filtes run, this should always be the last filter.
    cached_response(action_entity_map: { agents_groups: AgentGroup.name })

    def agents_groups
      oncall_enabled = current_account.oncall_scheduling_enabled?

      all_groups = current_account.groups
      ws_ids = current_account.workspaces_from_cache_by_display_ids.keys
      all_groups = all_groups.where(workspace_id: ws_ids)
      groups = GroupBlueprint.render_as_hash(all_groups.includes(:agent_groups).order('name'), view: :ember_bootstrap, oncall_enabled: oncall_enabled)

      all_agents = current_account.all_users.technicians.includes({ agent_groups: :group }, :agent).order_by_name
      # Batch prefetch PRIVILEGED_WORKSPACES for all agents in batched memcache calls
      User.prefetch_privileged_workspaces_for_users(all_agents)
      agents = UserBlueprint.render_as_hash(all_agents, view: :ember_bootstrap)

      @response_data = {
        agents: agents,
        groups: groups
      }
      render "/response"
    end

    def business_objects
      objects = current_account.business_objects.where(id_field: true)
                               .map { |obj| { id: obj.id, title: obj.title } }
      @response_data = { business_objects: objects }

      render "/response"
    end
  end
end
