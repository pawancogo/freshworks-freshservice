# frozen_string_literal: true
class Search::Fql::CatalogItemVisibility
  def initialize(account, user)
    @account = account
    @user = user
  end

  def self.build(account, user)
    new(account, user).build
  end

  # "<all agents> OR (<agents in specific groups>) OR (<agents in specific workspaces>)"
  def build
    build_fql.to_s.squish
  end

  def build_fql
    return all_agents_query.f_or(group_agents_query.parenthesize).f_or(workspace_agents_query.parenthesize)

    Search::Fql.new('agent_group_visibility', WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:all_agents])
      .or('agent_group_visibility', 'null')
      .or('agent_group_visibilities_group_id', @user.agent_group_ids)
  end

  def build_user_fql(visiblity_filter, force_visibility_for_admin = false)
    if @user.customer?
      return all_requesters_query if requester_group_ids.blank?
      all_requesters_query.f_or(requester_groups_query.parenthesize)
    elsif visiblity_filter && (force_visibility_for_admin || !@user.admin_tasks)
      build_fql
    end
  end

  private

  def all_agents_query
    Search::Fql.new('agent_group_visibility', WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:all_agents])
      .or('agent_group_visibility', 'null')
  end

  def group_agents_query
    visibility_fql = Search::Fql.new('agent_group_visibility', WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level])
    agent_group_ids = @user.agent_group_ids.insert(0, 0)
    group_fql = Search::Fql::GenericQuery.new(key: 'agent_group_visibilities_group_id', values: agent_group_ids, all_ids: @account.groups_from_cache.map(&:id).insert(0, 0)).build_condition
    Search::Fql.create_from_query("#{visibility_fql} AND #{group_fql}")
  end

  def workspace_agents_query
    visibility_fql = Search::Fql.new('agent_group_visibility', WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:workspace_level])
    workspace_ids = @user.user_workspaces(:manage_tickets).map(&:display_id).dup.insert(0, 0)
    workspace_fql = Search::Fql::GenericQuery.new(key: 'agent_workspace_visibilities_workspace_id', values: workspace_ids, all_ids: @account.workspaces_from_cache.map(&:display_id).insert(0, 0)).build_condition
    Search::Fql.create_from_query("#{visibility_fql} AND #{workspace_fql}")
  end

  def all_requesters_query
    Search::Fql.new('group_visibility', Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:all_requesters])
          .or('group_visibility', 'null')
  end

  def requester_groups_query
    Search::Fql.new('group_visibility', Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level])
          .and('group_visibilities_group_id', requester_group_ids)
  end

  def requester_group_ids
    @_requester_group_ids ||= @user.requester_group_ids
  end
end
