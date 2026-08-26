# frozen_string_literal: true
class WorkspacePrivilegeBlueprint < ApplicationBlueprint
  view :basic do
    fields :user_id, :workspace_id, :leader
    field(:agent_id) { |workspace_priv| workspace_priv.user.agent&.id || workspace_priv.agent_id }
  end

  view :central_heavy_fields do
    field(:agent_id) { |workspace_priv|  workspace_priv.user.agent&.id }
  end

  view :associated_skeleton do
    field :matching_scopes_adv, name: :agent_scopes_adv
  end

  view :central_associations do
    association :workspace, blueprint: WorkspaceBlueprint, view: :workspace_association
  end

  view :achievement_info do
    fields :workspace_id, :scoreboard_level_id, :points
    field(:name) { |ws_priv| ws_priv.workspace.name }
    field(:workspace_logo) { |ws_priv| ws_priv.workspace.logo_url }
    field(:current_level_name) { |ws_priv| ws_priv.level&.name }
    field(:next_level_name) { |ws_priv| ws_priv.next_level&.name }
    field(:req_next_level_points) { |ws_priv| ws_priv.next_level&.points.to_i - ws_priv.points.to_i }
    field(:quests) do |ws_priv|
      ws_priv.achieved_quests.collect { |ach_quest| { points: ach_quest.quest.points, badge_name: ach_quest.quest.badge[:name], badge_classname: ach_quest.quest.badge[:classname] } }
    end
    field(:scoreboard_levels) do |ws_priv|
      ws_priv.workspace.scoreboard_levels.level_up_for(ws_priv.level).collect { |sb_level| { id: sb_level.id, name: sb_level.name } }
    end
  end

  view :config_export do
    field :user do |ws_priv|
      ws_priv.user.api_name
    end
    transform InstanceManagement::UserRolesInfoTransformer
  end

  # not supporing ws privilege in IM today.
  # view :config_dependencies do
  #   association :user, blueprint: InstanceManagement::EntityDependencyBlueprint do |wp, _options|
  #     wp.user&.im_dependency_root
  #   end
  #   field :dependencies do |ws_priv, _options|
  #     InstanceManagement::UserRolesInfoTransformer.new.transform_dependency(ws_priv.attributes.with_indifferent_access, ws_priv)
  #   end
  #   transform InstanceManagement::DependencyTransformer
  # end
end
