# frozen_string_literal: true
class Asset::LoadRelationship
  include Asset::AssociationHelper

  def initialize(args)
    @downstream_parent_nodes_by_type, @upstream_parent_nodes_by_type, @relationship_ids, @user_id_of_agents, @edges, @unique_nodes, @unique_asset_ids = {}, {}, {}, [], [], Set.new, Set.new
    @account = args[:account]
    @module_name = args[:module_name]
    @module_obj = args[:module_obj]
    @node_type = args[:node_type]
    @level = args[:level]
    @ci_types_map = args[:ci_types_map]
    @current_user = args[:current_user]
  end

  def call
    @max_relationships_per_level_reached = false
    @unique_nodes << node_attributes(module_obj)
    @downstream_parent_nodes_by_type[node_type] = @upstream_parent_nodes_by_type[node_type] = module_obj.id
    level.times do
      load_downstream_relationships
      load_upstream_relationships
    end
    add_gray_out_info_for_agents
    add_open_incident_info_for_assets
    { unique_nodes: unique_nodes, edges: edges, max_relationships_per_level_reached: @max_relationships_per_level_reached }
  end

  private

  attr_reader :account, :module_name, :module_obj, :node_type, :level, :ci_types_map, :current_user, :downstream_parent_nodes_by_type, :upstream_parent_nodes_by_type, :relationship_ids, :user_id_of_agents, :edges, :unique_nodes, :unique_asset_ids, :last_record

  def scoper
    account.ci_relationships
  end

  def load_downstream_relationships
    return unless downstream_parent_nodes_by_type.present?
    relationships = scoper.includes(:relationship, :primary, :secondary).where(conditions('down', downstream_parent_nodes_by_type)).order(:id).limit(Asset::RelationshipConstants::MAX_RELATIONSHIPS_PER_LEVEL + 1)
    last_record = relationships.last if relationships.size > Asset::RelationshipConstants::MAX_RELATIONSHIPS_PER_LEVEL
    @downstream_parent_nodes_by_type = {}
    relationships.each do |relationship|
      @max_relationships_per_level_reached = true and return if last_record && (last_record.id == relationship.id)
      add_to_edges(relationship.id, edge_attributes(relationship, 'down'))
      add_to_nodes(node_attributes(relationship.secondary))
      add_to_downstream_parent_nodes(relationship)
    end
  end

  def load_upstream_relationships
    return unless upstream_parent_nodes_by_type.present?
    relationships = scoper.includes(:relationship, :primary, :secondary).where(conditions('up', upstream_parent_nodes_by_type)).order(:id).limit(Asset::RelationshipConstants::MAX_RELATIONSHIPS_PER_LEVEL + 1)
    last_record = relationships.last if relationships.size > Asset::RelationshipConstants::MAX_RELATIONSHIPS_PER_LEVEL
    @upstream_parent_nodes_by_type = {}
    relationships.each do |relationship|
      @max_relationships_per_level_reached = true and return if last_record && (last_record.id == relationship.id)
      add_to_edges(relationship.id, edge_attributes(relationship, 'up'))
      add_to_nodes(node_attributes(relationship.primary))
      add_to_upstream_parent_nodes(relationship)
    end
  end

  def node_attributes(node)
    node_attrs = {}
    if node.is_a?(Cmdb::ConfigItem)
      ci_type = ci_types_map[node.ci_type_id]
      @unique_asset_ids << node.id
      node_attrs[:id] = node.id
      node_attrs[:display_id] = node.display_id
      node_attrs[:type] = 'asset'
      node_attrs[:name] = node.name
      node_attrs[:asset_type_id] = ci_type.id
      node_attrs[:asset_type_ref_id] = ci_type.ref_id
      node_attrs[:asset_type_name] = ci_type.label
      node_attrs[:forbidden] = true unless current_user.has_asset_permission?(node)
      node_attrs[:health] = node.health if node.service_aware?
    else
      node_attrs[:id] = node.id
      node_attrs[:type] = node.is_a?(User) ? 'requester' : node.class.to_s.demodulize.downcase
      node_attrs[:name] = node.name
    end

    if node.is_a?(Cmdb::Application)
      node_attrs[:forbidden] = true unless current_user.privilege?(:view_ci, node)
    end

    add_gray_out_info_for_asset_and_user(node_attrs, node)
  end

  def edge_attributes(record, stream)
    {
      relationship_name: stream.eql?('up') ? record.relationship.backward_relationship : record.relationship.forward_relationship,
      stream: stream,
      source_id: record.primary.is_a?(Cmdb::ConfigItem) ? record.primary.display_id : record.primary_id,
      target_id: record.secondary.is_a?(Cmdb::ConfigItem) ? record.secondary.display_id : record.secondary_id,
      relationship_id: record.id
    }
  end

  def add_gray_out_info_for_asset_and_user(node_attrs, node)
    case node
      when Cmdb::ConfigItem
        node_attrs[:gray_out] = true if node.deactivated_asset?
      when User
        node_attrs[:gray_out] = true if node.deactivated_user? || node.forgotten?
      when Agent
        node_attrs[:user_id] = node.user_id
        @user_id_of_agents << node.user_id
    end
    node_attrs
  end

  def add_to_edges(relationship_id, edge_attrs)
    edge_attrs[:hidden] = true if relationship_ids[relationship_id]
    @relationship_ids[relationship_id] = true
    @edges << edge_attrs
  end

  def add_to_nodes(node_attrs)
    @unique_nodes << node_attrs
  end

  def add_to_downstream_parent_nodes(relationship)
    @downstream_parent_nodes_by_type[relationship.secondary_type] ||= []
    @downstream_parent_nodes_by_type[relationship.secondary_type] << relationship.secondary_id
  end

  def add_to_upstream_parent_nodes(relationship)
    @upstream_parent_nodes_by_type[relationship.primary_type] ||= []
    @upstream_parent_nodes_by_type[relationship.primary_type] << relationship.primary_id
  end

  def last_record=(relationship)
    @last_record = relationship
  end

  def visible_users
    @visible_user_ids ||= account.users.visible.where(delta: true, id: user_id_of_agents).ids
  end

  def add_gray_out_info_for_agents
    return unless user_id_of_agents.present?
    unique_nodes.each do |node|
      if node[:type].eql?('agent')
        node[:gray_out] = true unless visible_users.include?(node[:user_id])
        node.delete(:user_id)
      end
    end
  end

  def add_open_incident_info_for_assets
    return unless unique_asset_ids.present?
    asset_vs_inc_map = open_incidents_count_for_assets(unique_asset_ids)
    unique_nodes.each do |node|
      if node[:type].eql?('asset')
        node[:open_incidents_count] = asset_vs_inc_map[node[:id]] if asset_vs_inc_map[node[:id]].present? && !node[:gray_out]
        node[:id] = node.delete(:display_id)
      end
    end
  end
end
