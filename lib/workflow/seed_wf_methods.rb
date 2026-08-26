# frozen_string_literal: true

module Workflow::SeedWfMethods
  include Workflow::OrchestrationData
  include LookupFields::FieldConstructionMethods

  WORKFLOW_ONLY_APPS = [ :slack , :gcalendar, :msteams]
  SYSTEM_USER_ID = 0

  def seed_data(args)
    @account = Account.current
    @app_name ||= CLOUD_APPS_MAP[args[:app_name]] || ORCH_APPS_MAP[args[:app_name]]
    return unless @app_name
    @configs = get_orch_config(args[:config])
    seed_items
  end

  private

  # This function will seed the workflows and service items together.
  # If either one of them already exist, will not seed the other one.
  def seed_items
    fetch_ci_type_id
    get_wf_position
    set_current_workspace

    workflow_data = workflows[@app_name]
    (service_items[@app_name].class == [].class) ? service_item_data = service_items[@app_name] : service_item_data ||= [] << service_items[@app_name]

    # Check if any catalog items need to be seeded before creating the category
    unless WORKFLOW_ONLY_APPS.include? @app_name
      needs_seeding = workflow_data.zip(service_item_data).any? do |workflow, service_item|
        !check_wf_exists(workflow[:name]) && !check_item_exists(service_item[:name])
      end

      seed_service_category if needs_seeding
    end

    create_cloud_agents_group # Creating creating agent group with admin and workspace admins
    create_requester_group # Creating requester group with no members to restrict access to catalog items of take action to requesters

    workflow_data.each_with_index do |workflow, index|
      next if check_wf_exists(workflow[:name])
      unless WORKFLOW_ONLY_APPS.include?(@app_name)
        # TODO: mo1ve this under a transaction, even if catalog item is seeded check for workflow as well
        next if check_item_exists(service_item_data[index][:name])
        Rails.logger.info("Seeding service catalog item: #{service_item_data[index][:name]}")
        seed_service_items(service_item_data[index])
        workflow = workflows[@app_name][index]
        workflow[:workspace_id] = @category&.workspace_id
      end
      Rails.logger.info("Seeding workflow: #{workflow[:name]}")
      seed_workflow_data(workflow)
      # Push main workflow event to es, if its seeded in active state
      send_main_event_to_es(service_item_data[index][:name])
    end
  end

  def check_item_exists(item_name)
    return if WORKFLOW_ONLY_APPS.include? @app_name
    @account.catalog_items.find_by(name: item_name)
  end

  def check_wf_exists(wf_name)
    @account.workflows.find_by(name: wf_name)
  end

  def get_orch_config(config)
    (config['storeData'].length > 0) ? config['storeData'][0]['account_name'] : ''
  end

  def items_scoper
    @account.catalog_items.active
  end

  def data_ids
    @data_ids ||= {}
  end

  def seed_service_category
    category_name = SERVICE_CATEGORY[@app_name]
    category_name = 'Devops' if @app_name == :aws
    @category = @account.catalog_categories.find_or_create_by(name: category_name)
    @category.workspace_id = ::WorkspaceStrategies::Helpers::OrchestrationData.fetch(:seeding_target_workspace, @category.workspace_id)
    @category.save!
    @category_id = @category.id
  end

  def seed_service_items(service_item, sr_visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft])
    sr_visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[service_item[:visibility]] if service_item[:visibility].present?
    short_desc = service_item[:short_description] || service_item[:description]
    item = items_scoper.new( name: service_item[:name], short_description: short_desc, description: service_item[:description], category_id: @category_id, fields: [], package: service_item[:package], visibility: sr_visibility, icon_name: service_item[:icon_name])
    item.workspace_id = @category.workspace_id
    item.fields = service_item[:fields].each_with_object([]) { |field, response| response << DEFAULT_OPTIONS.merge(field).merge(type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[field[:field_type]]) }
    item.fields.second.name = "cf_asset_#{Account.current.id}" if item.name.eql?('Attach Disk - AWS') && @app_name.eql?(:aws_discovery)
    if CLOUD_APPS_MAP.value?(@app_name)
      item.group_visibility = 2
      item.agent_group_visibility = 2
    end
    change_number_columnn(item) if @app_name == :okta
    build_item(item, service_item) if item.save!
    assign_group_visibility_to_catalog_item(item)
  end

  def change_number_columnn(item)
    item.fields.detect { |field| field.label == 'Mobile' }.column_name = 'bigint_ri_01'
  end

  def build_item(item, service_item)
    catalog_items_id[item.name] = item.id.try(:to_s)
    data_ids[item.name] = item.display_id
    modify_look_up_field_mapping(item, LOOKUP_FIELD_SUPPORTED_MODULES[:service_catalog])
    SidekiqWorker.enqueue(CatalogItemFormserv, { to_db: true, item_id: item.id })
    additional_items = { service_item[:name] => service_item[:additional_items] } if service_item[:additional_items]
    seed_additional_items(additional_items)
  end

  def create_requester_group
    return unless CLOUD_APPS_MAP.value?(@app_name)
    @requester_group = Account.current.requester_groups.find_or_create_by(name: 'FS Cloud Requester Restricted', description: 'Closed group to restrict Cloud catalog access to all requesters', filter_data: {})
  end

  def assign_group_visibility_to_catalog_item(catalog_item)
    return unless CLOUD_APPS_MAP.value?(@app_name)
    catalog_item.requester_group_visibilities.find_or_create_by(item_id: catalog_item.id, group_id: @requester_group.id, category_id: catalog_item.category_id, group_type: 1)
    catalog_item.agent_group_visibilities.find_or_create_by(item_id: catalog_item.id, group_id: @cloud_group.id, category_id: catalog_item.category_id, group_type: 2)
  end

  # Add users with admin role or in case of esm include workspace admin as well, primary worksace is being set in this worker
  def agents_to_add
    users_to_select = Workspace.current.users
    @agents_to_add = users_to_select.select { |user| user.roles.any? { |role| role.admin_role? || role.system_role } || user.workspace_admin? }
  end

  def create_cloud_agents_group
    return unless CLOUD_APPS_MAP.value?(@app_name)
    agents_to_add
    cloud_agents_group_params = { name: 'FS Cloud Agent', description: 'Closed group to restrict Cloud catalog access to all requesters', agent_groups_attributes: add_cloud_agents_to_group } # restricted: false, approval_required: true,
    cloud_agents_group_params[:workspace_id] = Workspace.current.display_id
    @cloud_group = Account.current.groups.find_by(name: 'FS Cloud Agent')
    if @cloud_group.blank?
      Group.create!(cloud_agents_group_params)
      @cloud_group = Account.current.groups.find_by(name: 'FS Cloud Agent')
    else
      @cloud_group = Account.current.groups.find_by(name: 'FS Cloud Agent')
    end
  end

  def add_cloud_agents_to_group
    @agents_to_add.map.with_index { |agent, _index| { user_id: agent.id } }
  end

  def seed_additional_items(additional_items)
    additional_items.each do |parent, additionals|
      items = @account.catalog_items.where(name: additionals.keys.push(parent)).each_with_object({}) { |obj, hsh| hsh[obj.name] = obj }
      parent_item = items.delete(parent)
      items.each_with_index do |(name, child_item), position|
        parent_item.item_mappings.create( additional_item_id: child_item.id, mandatory: additionals[name], position: position + 1 )
      end
    end
  end

  def seed_workflow_data(workflow)
    Rails.logger.info("Seeding workflow: #{workflow[:name]}")
    ActsAsTenant.current_tenant = @account
    system_user_id = @account.all_users.find_by(user_role: User::USER_TYPE_CODE[:system_user]).try(:id)
    ActiveRecord::Base.transaction do
      events = workflow.delete :events
      wf = create_workflow(workflow, system_user_id)
      events.each do |event|
        nodes = event.delete :nodes
        event_created = create_event(event, wf)
        nodes.each do |node|
          create_node(node, event_created.id)
        end
      end
      wf.status = workflow[:status]
      wf.save
    end
  end

  def field_name(label, parent_id)
    "#{label.strip.gsub(/\s/, '_').gsub(/\W/, '').downcase}_#{parent_id}"
  end

  def get_wf_position
    @wf_position = @account.all_workflows.where(module_id: 1).maximum(:position).to_i
  end

  def create_workflow(args, system_user_id)
    workflow = Workflow::WfBase.seed(:account_id, :name) do |wf|
      wf.account_id = @account.id
      wf.name = args[:name]
      wf.description = args[:description]
      wf.status = args[:status]
      wf.position = args[:position]
      wf.module_id = args[:module_id]
      wf.additional_config = args[:additional_config]
      wf.last_updated_user_id = system_user_id
      wf.workspace_id = (args[:workspace_id] || ::WorkspaceStrategies::Helpers::OrchestrationData.fetch(:seeding_target_workspace))
      add_activation_info(wf, args)
    end
    workflow.reload
    workflow
  end

  def add_activation_info(obj, args)
    case args[:status]
    when Workflow::STATES[:active]
      obj.activated_by = SYSTEM_USER_ID
      obj.activated_at = Time.zone.now
    when Workflow::STATES[:inactive]
      obj.deactivated_by = SYSTEM_USER_ID
      obj.deactivated_at = Time.zone.now
    end
  end

  def create_event(args, workflow)
    workflow_event = Workflow::WorkflowEvent.seed do |wf_event|
      wf_event.account_id = @account.id
      wf_event.workflow_id = workflow.id
      wf_event.wf_node = args[:wf_node]
      wf_event.data = args[:data]
      wf_event.flow = args[:flow]
      wf_event.label = args[:label]
      wf_event.additional_config = args[:additional_config]
      wf_event.workspace_id = workflow.workspace_id
    end
    workflow_event.reload
    workflow_event
  end

  def create_node(args, event_id)
    workflow_node = Workflow::WorkflowNode.seed do |wf_node|
      wf_node.account_id = @account.id
      wf_node.wf_event_id = event_id
      wf_node.label = args[:label]
      wf_node.wf_node = args[:wf_node]
      wf_node.data = args[:data]
      wf_node.additional_config = args[:additional_config]
    end
    workflow_node.reload
    workflow_node
  end

  def send_main_event_to_es(wf_name)
    wf = @account.workflows.find_by(name: wf_name)
    wf.main_event.workflow_activate_dependencies if wf.present? && wf.active?
  end

  def set_current_workspace
    Account.current.workspaces_from_cache_by_display_ids.fetch(::WorkspaceStrategies::Helpers::OrchestrationData.fetch(:seeding_target_workspace)).make_current # Setting current workspace
  end
end
