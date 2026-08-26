# encoding: utf-8
module Asset::Mobile::ConfigItem
  include Asset::CiTypeToAssetType

#Method with returns data for Main Fields In Asset Form 
#has to be removed once the new API is used widely
def item_props    
    main_fields = [ 
              item_hash("text",          "name",           "default_display_name","Display Name", true),              
              item_hash("html_paragraph", "description",   "default_description", "Description" , false),
              item_hash("dropdown_blank", "impact",        "default_impact",      "Impact",       true),
              item_hash("dropdown_blank", "ci_type_id",    "default_ci_type",     I18n.t(ci_type_to_asset_type("cmdb.items.new.type")),      true),
              item_hash("dropdown_blank", "agent_id",      "default_agent",       "Managed By",   false),
              item_hash("dropdown_blank", "department_id", "default_department",  "Department",   false), 
              item_hash("dropdown_blank", "group_id",      "default_group",       "Group",        false),     
              item_hash("requester",      "user_id",       "default_requester",   "Used By",      false),
              item_hash("dropdown_blank", "location_id",   "default_location",    "Location",     false),                        
            ]   
end

#Method with returns data for Main Fields In Asset Form for new Mobile Api
def main_props(department = nil)
  array = []
  general_fields = []
  assignment_fields =[]
  default_fields = Cmdb::CmdbConstants::default_asset_fields
  Cmdb::CiTypeField.required_default_fields.pluck(:name).each do |field_name|
    default_fields[field_name][:required] = true
  end
  default_fields.each do |field_name, field_data|
    field_name = field_data[:column_name]
    if field_name == "department_id"
      current_field_hash = field_hash_for_department(Cmdb::CmdbConstants::CI_DEFAULT_FIELDS_MOBILE_DOMTYPE[field_name], field_name, nil, msp_content_change(Cmdb::CmdbConstants::CI_DEFAULT_FIELDS_MOBILE_TRANSLATION[field_name]), field_data[:required], department)
    else
      current_field_hash = prepare_field_hash_mobile(Cmdb::CmdbConstants::CI_DEFAULT_FIELDS_MOBILE_DOMTYPE[field_name], field_name, nil, t(Cmdb::CmdbConstants::CI_DEFAULT_FIELDS_MOBILE_TRANSLATION[field_name]), field_data[:required])
    end
    field_data[:category] == "general" ? general_fields.push(current_field_hash) : assignment_fields.push(current_field_hash)
  end
  array << {
      :fields_header => I18n.t(ci_type_to_asset_type("cmdb.items.new.profile")),
      :fields => general_fields
    }
  array << {
    :fields_header => t("cmdb.items.new.assignment"),
    :fields => assignment_fields
          } 
  array
end

def costSection
  costHeader =  {
                  :fields_header => t('cmdb.items.cost'),
                  :fields => [
                                 prepare_field_hash_mobile('number',        'salvage',         nil, t('cmdb.items.salvage'),         false),
                                 prepare_field_hash_mobile('dropdown_blank', 'depreciation_id', nil, t('itil.product_type.depreciation_type'), false),
                                ]
                 }

end

private

def item_hash(dom_type, field_name, field_type, label, required)
     {  
       item_field:  prepare_field_hash_mobile(dom_type, field_name, field_type, label, required)
      }
end

def prepare_field_hash_mobile(dom_type, field_name, field_type, label, required)
  final_hash = { choices: choices(field_name, @config_item),
                 dom_type: dom_type,
                 field_name: field_name,
                 field_type: field_type,
                 field_value: @config_item.try(field_name),
                 label: label,
                 required: required
               }
  final_hash.merge!(agent_groups: agent_group_map) if field_name == "agent_id"
  final_hash
end

def field_hash_for_department(dom_type, field_name, field_type, label, required,department)
  field_hash = prepare_field_hash_mobile(dom_type, field_name, field_type, label, required)
  field_hash[:searchable] = department_search_enabled?
  if field_hash[:searchable]
    if !department.try(:id).nil?
       field_hash[:choices] = [field_hash[:choices].detect{ |dept| dept if dept[1].to_i == department.try(:id) }]
    else
      field_hash[:choices] =  []
    end
  end
    field_hash
end

  def agent_group_map
    result = []
    resultset = current_account.users.userid_groupid_map
    overall = {}
    resultset.each do |record|
      if overall.key?(record.user_id)
        overall[record.user_id].push(record.group_id)
      else
        overall[record.user_id] = [record.group_id].compact
      end
    end
    overall.each do |key, value|
      result.push({
        agent_id: key,
        group_ids: value
      })
    end
    result
  end

  def available_workspaces(privilege = nil)
    workspaces = Workspace.get_workspaces(:view_ci, false)
    WorkspaceBlueprint.render_as_hash(workspaces, { view: :legacy_workspace_dropdown })
  end

  def fetch_groups(config_item)
    asset_workspace = config_item&.workspace
    asset_workspace = asset_workspace || Workspace.primary_workspace if Workspace.single_workspace_mode
    asset_workspace&.groups_from_cache || []
  end

  def fetch_agents(config_item)
    scoper = config_item&.workspace
    scoper = scoper || current_account if Workspace.single_workspace_mode
    scoper&.agents_from_cache || []
  end

 def choices(field_name, config_item = nil)
   case field_name
      when "department_id"
          fetch_departments_ci
      when "group_id"
          fetch_groups_for_ci(config_item)
      when "location_id"       
         location_tree_choice(current_account.cmdb_locations.arrange(:order => :name))
      when "agent_id"
          fetch_agents_for_ci(config_item)
      when "impact"
          Cmdb::ConfigItem.business_impact_values
       when "ci_type_id"
          get_ciTypes(Cmdb::CiType.find_from_cache(:all))
      when "user_id"
        get_ci_user_id
      when "depreciation_id"
        fetch_depreciation_id
      when 'workspace_id'
        available_workspaces(:view_ci)
      else
         []
   end
 end   

  def fetch_departments_ci
    current_account.departments.collect { |c| [(c.name), c.id] }
  end

  def fetch_groups_for_ci(config_item)
    fetch_groups(config_item).collect { |c| [(c.name), c.id] }
  end

  def fetch_agents_for_ci(config_item)
    fetch_agents(config_item).collect { |c| [(c.name), c.user_id] }
  end

  def get_ci_user_id
    user = current_account.all_users.find_by(id: @config_item.user_id) if @config_item && @config_item.user_id
    user ? [[user.name,  user.id]] : []
  end

  def fetch_depreciation_id
    current_account.cmdb_depreciations.collect { |c| [(c.name), c.id] }
  end

  def location_tree_choice(hashArg)
    arrayArg=[]
    hashArg.each do |key,val|
      this_node = {     
           :id => key.id,           
           :name => key.name,
           :depth => key.depth,
           :child => location_tree_choice(val)
      }
      arrayArg << this_node
    end
    arrayArg
  end

  def get_ciTypes(ci_types)
      arrayArg=[]
      ci_types.each do |ci_type|    
        this_node = {     
             :id => ci_type.id,           
             :name => ci_type.label, 
             :ancestry => ci_type.ancestry
        }
        arrayArg << this_node
      end
      arrayArg
   end


end
