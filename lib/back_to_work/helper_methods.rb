# frozen_string_literal: false
module BackToWork::HelperMethods
  include BackToWork::Constants

  def seed_data(args)
    set_primary_workspace_as_current
    resp = seed_service_category
    if resp
      seed_service_items
      seed_workflow_data
    end
    trigger_app_webhook(args[:targetUrl])
  end

  private

  def get_field(options)
    options[:custom] ||= true
    options[:placeholder] ||= ''
    options[:required] ||= true
    options[:visible] = true
    options[:id] = options[:generate_id] ? generate_form_id : nil
    options[:choices] ||= []
    options[:action] ||= 'create'
    options[:type] = Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[options[:type]]
    options[:fields] ||= []
    options[:position] ||= nil
    options[:name] = nil
    options[:hint] = ''
    options[:nodegroup_skip] = false
    options[:parent_id] = nil
    options[:field_options] ||= {}
    options[:field_options][:pdf] ||= 'true'
    options[:field_options][:visible_in_portal] ||= 'true'
    options[:field_options][:visible_in_public] ||= false
    options[:required_for_closure] ||= false
    options.except!(:item, :parent_field,
                    :lookup_field_type, :generate_id)
    options
  end

  def build_dynamic_section_data(options)
    dynamic_dd = get_field(options.except(:section_fields))
    dynamic_dd[:field_options][:isSection] = 'true'
    dynamic_dd[:field_options][:section_info], dynamic_dd[:fields] = [], []
    sec_fields = options[:section_fields]
    form_ids = {}
    sec_fields.each_with_index do |sec_field, ind|
      field_ids = []
      opts = {}
      ch = dynamic_dd[:choices][ind]
      if sec_field[:same_field].present?
        field_id = form_ids[sec_field[:label]]
        ch[:dependent_ids] = { field: [field_id] }
        dynamic_dd[:field_options][:section_info] << { sectionFields: [field_id], sectionChoices: [ch[:value]] }
      else
        opts.merge!(sec_field)
        opts.merge!({ generate_id: :true })
        f = get_field(opts)
        f.except!(:parent_id)
        dynamic_dd[:fields] << f
        field_ids << f[:id]
        ch[:dependent_ids] = { field: field_ids }
        dynamic_dd[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [ch[:value]] }
        form_ids[sec_field[:label]] = f[:id]
      end
    end
    dynamic_dd[:field_options][:section_info] = dynamic_dd[:field_options][:section_info].to_json
    dynamic_dd
  end

  def generate_form_id
    UUIDTools::UUID.timestamp_create.hexdigest
  end

  def build_lookup_field(datasource, options = {})
    lookup_field = get_field(options)
    lookup_field[:field_options]['data_source'] = LookupFields::Constants::DATA_SOURCES_BY_TOKEN[datasource].to_s
    lookup_field[:field_options]['link'] = '/lookup_choices'
    lookup_field[:field_options]['conditions'] = '[]'
    lookup_field.except!(:choices)
    lookup_field
  end

  def to_formserv_format(fields)
    return [] unless fields
    response = []
    fields.map do |field|
      opts = {}
      if field[:type] == :custom_lookup_bigint
        opts.merge!(field)
        field = build_lookup_field(field[:lookup_field_type].to_sym, opts )
        response << field
      elsif field[:section_fields].present?
        opts.merge!(field)
        field = build_dynamic_section_data(opts)
        response << field
      else
        opts.merge!(field)
        field = get_field(opts)
        response << field
      end
    end
    response
  end

  def seed_service_category
    category = account.catalog_categories.new(name: category_name, description: SERVICE_CATEGORY[:description])
    category.workspace_id = current_workspace_id
    res = category.save
    data_ids['service_category'] << category.id if res
    res
  end

  def seed_service_items
    category_id = account.catalog_categories.find_by(name: category_name).try(:id)
    field_labels = {}
    service_items.each do|service_item|
      additional_items = {}
      item_fields = to_formserv_format(service_item[:fields])
      short_desc = service_item[:short_description] || service_item[:description]
      item = items_scoper.new( name: service_item[:name], short_description: short_desc,
                               description: service_item[:description],
                               category_id: category_id,
                               fields: item_fields, package: service_item[:package],
                               visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft],
                               icon_name: service_item[:icon_name]
                               )
      item.workspace_id = current_workspace_id
      res = item.save
      if res
        catalog_items_id[item.name] = item.id.try(:to_s)
        data_ids['service_item_ids'] << item.id
        data_ids['service_item_disp_ids'] << item.display_id

        item.fields.each do | field |
          field_labels.merge!( { field.label => field.name } )
          field.sec_fields.each do | sec_field |
            field_labels.merge!( { sec_field.label => sec_field.name } )
          end
        end
        SidekiqWorker.enqueue(CatalogItemFormserv, { to_db: true, item_id: item.id })

        additional_items = { service_item[:name] => service_item[:additional_items] } if service_item[:additional_items]
        additional_items.each do |parent, additionals|
          items = account.catalog_items.where(name: additionals.keys.push(parent), category_id: category_id).each_with_object({}) { |obj, hsh| hsh[obj.name] = obj }
          parent_item = items.delete(parent)
          items.each_with_index do |(name, child_item), position|
            parent_item.item_mappings.create( additional_item_id: child_item.id,
                                              mandatory: additionals[name], position: position + 1 )
          end
        end
      end
    end
    data_ids['field_labels'] = field_labels
  end

  def items_scoper
    account.catalog_items.active
  end

  def seed_workflow_data
    ActsAsTenant.current_tenant = account
    system_user_id = User.find_by(user_role: User::USER_TYPE_CODE[:system_user]).try(:id)
    get_wf_position
    ActiveRecord::Base.transaction do
      workflows.each do |workflow|
        events = workflow.delete :events
        w = create_workflow(workflow,system_user_id)
        events.each do |event|
          nodes = event.delete :nodes
          e = create_event(event, w.id)
          nodes.each do |node|
            create_node(node, e.id)
          end
        end
        w.status = workflow[:status]
        res = w.save
        data_ids['workflow'] << w.id if res
      end
    end
  end

  def helpdesk_email
    return @helpdesk_email if defined?(@helpdesk_email)
    @helpdesk_email = account.email_configs.find_by(primary_role: true).try(:id).to_s
  end

  def get_wf_position
    @wf_position = account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).latest.maximum(:position).to_i
  end

  def category_name
    return @category_name if defined?(@category_name)
    category = account.catalog_categories.find_by(name: SERVICE_CATEGORY[:name])
    @category_name = category ? (SERVICE_CATEGORY[:name] + " (RTW)") : SERVICE_CATEGORY[:name]
  end

  def get_wf_name(wf_name)
    ActsAsTenant.with_tenant(account) do
      workflow = account.workflows.find_by(name: wf_name)
      new_wf_name = workflow ? (wf_name + " (RTW)") : wf_name
      new_wf_name
    end
  end

  def create_workflow(args,system_user_id)
    workflow = Workflow::WfBase.seed(:account_id, :name) do |s|
      s.account_id = account.id
      s.name = get_wf_name(args[:name])
      s.description = args[:description]
      s.status = args[:status]
      s.position = args[:position]
      s.module_id = args[:module_id]
      s.additional_config = args[:additional_config]
      s.last_updated_user_id = system_user_id
      s.workspace_id = current_workspace_id
      add_activation_info(s, args)
    end
    workflow.reload
    workflow
  end

  def add_activation_info(obj, args)
    case args[:status]
    when Workflow::STATES[:active]
      obj.activated_by = User.current.id
      obj.activated_at = Time.zone.now
    when Workflow::STATES[:inactive]
      obj.deactivated_by = User.current.id
      obj.deactivated_at = Time.zone.now
    end
  end

  def create_event(args, workflow_id)
    workflow_event = Workflow::WorkflowEvent.seed do |s|
      s.account_id = account.id
      s.workflow_id = workflow_id
      s.wf_node = args[:wf_node]
      s.data = args[:data]
      s.flow = args[:flow]
      s.label = args[:label]
      s.additional_config = args[:additional_config]
      s.workspace_id = current_workspace_id
    end
    workflow_event.reload
    workflow_event
  end

  def create_node(args, event_id)
    workflow_node = Workflow::WorkflowNode.seed do |s|
      s.account_id = account.id
      s.wf_event_id = event_id
      s.label = args[:label]
      s.wf_node = args[:wf_node]
      s.data = args[:data]
      s.additional_config = args[:additional_config]
    end
    workflow_node.reload
    workflow_node
  end

  def trigger_app_webhook(target_url)
    HTTParty.post(target_url, body: { data_ids: data_ids }.to_json )
  end

end
