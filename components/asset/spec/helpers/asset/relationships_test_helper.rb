# frozen_string_literal: true
module Asset::RelationshipsTestHelper
  include ServiceBot::ServiceBotHelper
  include Cmdb::CmdbTestHelper
  include Asset::RelationshipConstants

  SERVICE_ASSETS_PER_ACCOUNT = 20
  VMWARE_ASSETS_PER_ACCOUNT = 20
  WIN_ASSETS_PER_ACCOUNT = 20
  UNIX_ASSETS_PER_ACCOUNT = 20
  COMP_ASSETS_PER_ACCOUNT = 20
  APPLICATION_PER_ACCOUNT = 2
  USERS_PER_ACCOUNT = 50
  DEPARTMENTS_PER_ACCOUNT = 50

  def create_required_assets_and_applications(account, ci_types_by_label)
    asset_ids, application_ids = [], []
    type_and_count_hash = {
      'Services' => SERVICE_ASSETS_PER_ACCOUNT,
      'VMware Server' => VMWARE_ASSETS_PER_ACCOUNT,
      'Windows Server' => WIN_ASSETS_PER_ACCOUNT,
      'Unix Server' => UNIX_ASSETS_PER_ACCOUNT,
      'Computer' => COMP_ASSETS_PER_ACCOUNT,
      'Application' => APPLICATION_PER_ACCOUNT
    }

    type_and_count_hash.each do |type, count|
      count.times do
        (type == 'Application') ? application_ids << account.cmdb_applications.create(name: Faker::Name.name, status_id: Cmdb::Application::STATUS_CODES.key(:discovered)).id :
        asset_ids << account.config_items.create(name: Faker::Name.name, ci_type_id: ci_types_by_label[type].id, roots_ref_id: ci_types_by_label[type].ref_id).id
      end
    end
    [asset_ids, application_ids]
  end

  def create_required_users_and_departments(account)
    user_ids, department_ids = [], []
    USERS_PER_ACCOUNT.times do
      (user_ids << account.users.create(name: Faker::Name.name, email: Faker::Internet.email).id)
    end
    DEPARTMENTS_PER_ACCOUNT.times do
      (department_ids << account.departments.create(name: Faker::Name.name).id)
    end
    [user_ids, department_ids]
  end

  def construct_relationship_tree(module_name, max_rel_depth = 5, rel_per_node = 2)
    uniq_nodes = Set.new
    root_node = @account.send(module_name).first
    rel_type_min = @account.relationship_types.first.id
    rel_type_max = @account.relationship_types.maximum('id')
    load_all_nodes

    uniq_nodes << root_node
    next_level_ds_nodes = next_level_us_nodes = [ root_node ]
    (max_rel_depth - 1).times do
      # construct downstream tree upto the given depth
      leaf_nodes = []
      next_level_ds_nodes.each do |parent|
        @all_nodes.sample(rel_per_node).each do |child|
          rel_type = @account.relationship_types.where(id:rand(rel_type_min..rel_type_max)).first
          create_relationship(parent, child, rel_type)
          leaf_nodes << child
          uniq_nodes << child
        end
      end
      next_level_ds_nodes = leaf_nodes

      # construct upstream tree upto the given depth
      leaf_nodes = []
      next_level_us_nodes.each do |child|
        @all_nodes.sample(rel_per_node).each do |parent|
          rel_type = @account.relationship_types.where(id:rand(rel_type_min..rel_type_max)).first
          create_relationship(parent, child, rel_type)
          leaf_nodes << parent
          uniq_nodes << parent
        end
      end
      next_level_us_nodes = leaf_nodes
    end
    { root_node: root_node, uniq_nodes: uniq_nodes, node_count: uniq_nodes.size }
  end

  def load_all_nodes
    @all_nodes = []
    agent_user_ids = []
    @account.config_items.each do |asset|
      @all_nodes << asset
    end
    @account.cmdb_applications.each do |app|
      @all_nodes << app
    end
    @account.agents.each do |agent|
      @all_nodes << agent
      agent_user_ids << agent.user_id
    end
    @account.requesters.each do |requester|
      @all_nodes << requester
    end
    @account.departments.each do |department|
      @all_nodes << department
    end
  end

  def relationship_nodes_pattern(uniq_nodes)
    nodes_pattern = []
    uniq_nodes.each do |node|
      nodes_pattern << node_attributes(node)
    end
    nodes_pattern
  end

  def node_attributes(node)
    node_attrs = {}
    if node.is_a?(Cmdb::ConfigItem)
      ci_type = @ci_types_map[node.ci_type_id]
      node_attrs['id'] = node.display_id
      node_attrs['type'] = 'asset'
      node_attrs['name'] = node.name
      node_attrs['asset_type_id'] = ci_type.id
      node_attrs['asset_type_ref_id'] = ci_type.ref_id
      node_attrs['health'] = 2 if ci_type.id == 1
      node_attrs['asset_type_name'] = ci_type.label
      add_open_incident_info(node_attrs, node)
    else
      node_attrs['id'] = node.id
      node_attrs['type'] = node.is_a?(User) ? 'requester' : node.class.to_s.demodulize.downcase
      node_attrs['name'] = node.name
    end
    add_gray_out_info(node_attrs, node)
  end

  def relationship_index_pattern(relationships = [])
    relationship_res = { 'relationships' => [] }
    relationships.each do |relationship|
      relationship_res['relationships'] << relationship_pattern(relationship)
    end
    relationship_res
  end

  def relationship_pattern(relationship)
    {
      'id' => relationship.id,
      'relationship_type_id' => relationship.relationship_id,
      'primary_id' => get_primary_id(relationship),
      'primary_type' => Asset::RelationshipConstants::NODE_MODULE_NAME_BY_KLASS[relationship.primary_type.constantize]&.to_s&.singularize,
      'secondary_id' => get_secondary_id(relationship),
      'secondary_type' => Asset::RelationshipConstants::NODE_MODULE_NAME_BY_KLASS[relationship.secondary_type.constantize]&.to_s&.singularize,
      'created_at' => relationship.created_at,
      'updated_at' => relationship.updated_at
    }
  end

  def create_relationship(parent, child, rel_type)
    @account.ci_relationships.create(primary_id: parent.id, primary_type: parent.class.to_s, relationship_id: rel_type.id, secondary_id: child.id, secondary_type: child.class.to_s)
  end

  def bulk_create_relationships(sample_relationship_types, parent, child)
    rels = []
    sample_relationship_types.each do |i|
      rels << create_relationship(parent, child, i)
    end
    return rels
  end

  def fetch_relationships_with_parent_child(parent_type, child_type, parent, child)
    @account.ci_relationships.where('(primary_type = ? and primary_id = ?) or (secondary_type = ? and secondary_id = ?)', parent_type, parent.id, child_type, child.id).includes(:primary, :secondary).order('id desc')
  end

  def bulk_delete_success_pattern(rel_ids)
    rel_ids.map do |rel_id|
      {
        'id' => rel_id,
        'http_code' => 204
      }
    end
  end

  def construct_bulk_delete_invalid_errors(invalid_ids)
    error_array = []
    invalid_ids.each do |id|
      error_array << bulk_delete_invalid_error_pattern(id)
    end
    error_array
  end

  def bulk_delete_invalid_error_pattern(id)
    {
      'id' => id,
      'http_code' => 404,
      'error' => {
        'code' => 'invalid_id',
        'field' => 'ids',
        'nested_field' => nil,
        'message' => "There is no record matching the id: #{id}"
      }
    }
  end

  def add_gray_out_info(node_attrs, node)
    case node
      when Cmdb::ConfigItem
        node_attrs['gray_out'] = true if node.deactivated_asset?
      when User
        node_attrs['gray_out'] = true if node.deactivated_user? || node.forgotten?
      when Agent
        node_attrs['gray_out'] = true if node.deactivated_agent? || node.user.forgotten?
    end
    node_attrs
  end

  def add_open_incident_info(node_attrs, asset)
    updated_at = (Time.now - Asset::AssociationHelper::UNRESOLVED_ISSUES_TIME_WINDOW.days).utc
    open_incidents = asset.tickets.unresolved.where(['helpdesk_tickets.ticket_type = ? AND helpdesk_tickets.updated_at > ?', TicketConstants::ALL_TICKET_TYPES[0], updated_at]).count
    node_attrs['open_incidents_count'] = open_incidents if open_incidents > 0
    node_attrs
  end

  def private_create_params(primary_id, primary_type, secondary_id, secondary_type, rel_id, stream)
    {
      primary_id: primary_id,
      primary_type: primary_type,
      relationship_type: {
        id: rel_id,
        stream: stream
      },
      node_id: secondary_id,
      node_type: secondary_type
    }
  end

  def public_create_api_payload(primary_id, primary_type, secondary_id, secondary_type, rel_id)
    {
      primary_id: primary_id,
      primary_type: primary_type,
      secondary_id: secondary_id,
      secondary_type: secondary_type,
      relationship_type_id: rel_id
    }
  end

  def get_config_item_object
    @account.config_items.first
  end

  def get_agent_object
    @account.agents.first
  end

  def get_relationship_type_object
    @account.relationship_types.first
  end

  def get_primary_id(relationship)
    return relationship.primary.display_id if relationship.primary_type.eql?('Cmdb::ConfigItem')
    return relationship.primary.user_id if relationship.primary_type.eql?('Agent') && !@account.relationship_api_replace_user_id_with_agent_id?
    relationship.primary_id
  end

  def get_secondary_id(relationship)
    return relationship.secondary.display_id if relationship.secondary_type.eql?('Cmdb::ConfigItem')
    return relationship.secondary.user_id if relationship.secondary_type.eql?('Agent') && !@account.relationship_api_replace_user_id_with_agent_id?
    relationship.secondary_id
  end

  def get_config_item_by_id(id)
    @account.config_items.find_by(id: id)
  end

  def create_success_pattern(relationship_id, is_private = true)
    { 'location_url' => "/api/#{is_private ? '_' : 'v2'}/relationships/#{relationship_id}" }
  end

  def agent_detail_pattern(agent)
    {
      'name' => agent.name,
      'email' => agent.email,
      'avatar_url' => agent.avatar_url,
      'time_zone' => ActiveSupport::TimeZone[agent.time_zone]&.to_s,
      'location' => {
        'id' => agent.location_id,
        'name' => agent.location_name
      },
      'reporting_manager' => {
          'id' => agent.reporting_manager&.id,
          'name' => agent.reporting_manager&.name
        },
      'user_id' => agent.user_id,
      'groups' => agent.groups.limit(Asset::RelationshipConstants::MAX_LIST_SIZE_IN_NODE_DETAIL).map do |group|
        {
          'id' => group.id,
          'name' => group.name
        }
      end
    }
  end

  def requester_detail_pattern(requester)
    {
      'name' => requester.name,
      'email' => requester.email,
      'avatar_url' => requester.avatar_url,
      'time_zone' => ActiveSupport::TimeZone[requester.time_zone]&.to_s,
      'location' => {
        'id' => requester.location_id,
        'name' => requester.location_name
      },
      'reporting_manager' => {
          'id' => requester.reporting_manager&.id,
          'name' => requester.reporting_manager&.name
        },
      'id' => requester.id,
      'departments' => requester.departments.limit(Asset::RelationshipConstants::MAX_LIST_SIZE_IN_NODE_DETAIL).map do |dept|
        {
          'id' => dept.id,
          'name' => dept.name
        }
      end
    }
  end

  def department_detail_pattern(department)
    {
      'id' => department.id,
      'name' => department.name,
      'description' => department.description,
      'department_head' => {
        'id' => department.head_id,
        'name' => department.head_name
      },
      'prime_user' => {
        'id' => department.prime_user_id,
        'name' => department.prime_user_name
      },
      'department_members' => department.users.limit(Asset::RelationshipConstants::MAX_LIST_SIZE_IN_NODE_DETAIL).map do |dept_user|
        {
          'name' => dept_user.name,
          'id' => dept_user.id,
          'email' => dept_user.email
        }
      end
    }
  end

  def asset_detail_pattern(asset)
    {
      'display_id' => asset.display_id,
      'name' => asset.name,
      'asset_type' => asset.ci_type_name,
      'impact' => Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_KEY[asset.impact],
      'state_name' => asset.state_name,
      'used_by' => {
        'id' => asset.user_id,
        'name' => asset.used_by
      },
      'managed_by' => {
        'id' => asset.agent_id,
        'name' => asset.agent_name
      }
    }
  end

  def fetch_nodes_pattern(args)
    res = []
    load_ci_type(args)
    load_nodes(args)
    case args[:option]
    when 'assets'
      @nodes.each do |node|
        res << fetch_nodes_asset_pattern(node)
      end
    when 'requesters'
      @nodes.each do |node|
        res << fetch_nodes_requester_or_agent_pattern(node)
      end
    when 'agents'
      @nodes.each do |node|
        res << fetch_nodes_requester_or_agent_pattern(node)
      end
    when 'departments'
      @nodes.each do |node|
        res << fetch_nodes_department_pattern(node)
      end
    when 'applications'
      @nodes.each do |node|
        res << fetch_nodes_application_pattern(node)
      end
    end
    res = { 'nodes' => res }
    res['meta'] = {}
    res['meta']['count'] = @nodes.total_entries
    res
  end

  def load_nodes(args)
    if args[:option].eql?('assets')
      @nodes = @account.config_items.permissible(@agent).active.where(conditions(args)).order(:id).paginate(page: args[:page], per_page: args[:per_page])
    else
      module_association = (Asset::RelationshipConstants::MODULES_WITH_ALT_ASSOCIATION_NAME[args[:option].to_sym] || args[:option])
      @nodes = @account.send("#{module_association}")
      @nodes = @nodes.permissible(User.current) if module_association == 'cmdb_applications'
      @nodes = @nodes.where(conditions(args)).includes(includes(args)).order(:id).paginate(page: args[:page], per_page: args[:per_page])
    end
  end

  def conditions(args)
    if args[:option].eql?('assets') && @ci_type.present?
      conditional_query = ['ci_type_id in (?)', @ci_type.visible_subtree_ids]
    elsif args[:option].eql?('applications') && args[:status].present?
      conditional_query = softwar_status_condition(args)
    end
    if args[:option].eql?(args[:module_name])
      conditional_query ||= []
      current_node_cond = exclude_current_node(args)
      conditional_query[0] = (conditional_query.present? ? "(#{conditional_query[0]}) AND #{current_node_cond[0]}" : current_node_cond[0])
      conditional_query.concat(current_node_cond[1..-1])
    end
    conditional_query
  end

  def softwar_status_condition(args)
    status_query = []
    status_query << (args[:status].eql?('discovered') ? 'cmdb_applications.status_id is NULL or cmdb_applications.status_id = ?' : 'cmdb_applications.status_id = ?')
    status_query << Cmdb::Application::STATUS_KEYS_BY_LABELS[args[:status].to_sym]
    status_query
  end

  def exclude_current_node(args)
    id_query = (args[:option].eql?('assets') ? 'display_id != ?' : "#{Asset::RelationshipConstants::NODE_TABLE_BY_MODULE_NAME[args[:option].to_sym]}.id != ?" )
    [id_query, args[:id]]
  end

  def includes(args)
    [:user] if args[:option].eql?('agents')
  end

  def load_ci_type(args)
    return unless args[:ci_type_id].present?
    @ci_type = Cmdb::CiType.find_from_cache({id: args[:ci_type_id]})
  end

  def fetch_nodes_asset_pattern(asset)
    {
      'id' => asset.id,
      'display_id' => asset.display_id,
      'name' => asset.name
    }
  end

  def fetch_nodes_requester_or_agent_pattern(user)
    {
      'id' => user.id,
      'name' => user.name,
      'email' => user.email
    }
  end

  def fetch_nodes_department_pattern(dept)
    {
      'id' => dept.id,
      'name' => dept.name
    }
  end

  def fetch_nodes_application_pattern(app)
    {
      'id' => app.id,
      'name' => app.name
    }
  end

  def discovered_software_array
    suffix = SecureRandom.hex(4)
    discovered_software = [
      create_cmdb_application({
        name: "Test-#{suffix}-discovered-app",
        status_id: Cmdb::Application::STATUS_CODES.key(:discovered)
      })
    ]
    discovered_software << create_cmdb_application({ name: "Test-#{suffix}-other-app", status_id: nil })
    discovered_software
  end
end
