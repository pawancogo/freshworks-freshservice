module Itil::AdminHelper
  include Import::CustomField
  include Cache::Memcache::Itil::Workspace
  def get_reorder_hash scope
    reorder_hash = {}
    positions = (1..scope.size).to_a.shuffle
    scope.each_with_index do |obj, index| 
      reorder_hash[obj.id] = positions[index] 
    end
    reorder_hash
  end

  def itil_custom_fields(module_name: :problem, formserv_only_mode: false, local_workspace_fields: false)
    if module_name.to_sym == :problem && formserv_only_mode
      itil_formserv_fields(module_name, local_workspace_fields)
    else
      fetch_itil_custom_fields(module_name)
    end
  end

  def fetch_itil_custom_fields(module_name)
    form_field = @account.send("#{module_name}_fields").visible.map do |field|
       {
         :field_type             => field.field_type,
         :id                     => field.id,
         :name                   => field.name,
         :type                    => field.dom_type,
         :label                  => ( field.is_default_field? ) ? I18n.t("#{field.class.name.split("::").second.underscore.pluralize}.fields.#{field.name}") : field.label,
         :description            => field.description,
         :position               => field.position,
         :active                 => field.active,
         :required               => field.required,
         :required_for_closure   => field.required_for_closure, 
         choices: get_itil_field_choices(field),
         :levels                 => field.levels
       }.merge!(add_meta_fields(field, module_name))
    end
  end

  def planning_fields
    form_field = @account.change_planning_fields.visible.map do |field|
      {
          :field_type             => field.field_type,
          :id                     => field.id,
          :name                   => field.name,
          :type                    => field.dom_type,
          :label                  => ( field.is_default_field? ) ? I18n.t("#{field.class.name.split("::").second.underscore.pluralize}.fields.#{field.name}") : field.label,
          :description            => field.description,
          :position               => field.position,
          :active                 => field.active,
          :required               => field.required,
          :required_for_closure   => field.required_for_closure,
          choices: get_itil_field_choices(field),
          :levels                 => field.levels
      }
    end
  end

  def add_meta_fields(field, module_name)
    if module_name.eql?("change")
      {
          helptext: field.helptext,
          placeholder: field.placeholder,
          level2_placeholder: field.level2_placeholder,
          level3_placeholder: field.level3_placeholder,
      }
    else
      {}
    end
  end

  def field_details
    [{"field_type"=>"default_requester", "id"=>1, "label"=>"Requester", "description"=>"Change requester", "position"=>1, "active"=>true, "required"=>true, "required_for_closure"=>false, "choices"=>[], "levels"=>nil, "type"=>"text"},
     {"field_type"=>"default_subject", "id"=>2, "label"=>"Subject", "description"=>"Change subject", "position"=>2, "active"=>true, "required"=>true, "required_for_closure"=>true, "choices"=>[], "levels"=>nil, "type"=>"text"},
     {"field_type"=>"default_status", "id"=>3, "label"=>"Status", "description"=>"Change status", "position"=>3, "active"=>true, "required"=>true, "required_for_closure"=>true, "choices"=>[{"status_id"=>1, "name"=>"Open", "deleted"=>false, "is_default"=>true}, {"status_id"=>2, "name"=>"Planning", "deleted"=>false, "is_default"=>true}, {"status_id"=>3, "name"=>"Awaiting Approval", "deleted"=>false, "is_default"=>true}, {"status_id"=>4, "name"=>"Pending Release", "deleted"=>false, "is_default"=>true}, {"status_id"=>5, "name"=>"Pending Review", "deleted"=>false, "is_default"=>true}, {"status_id"=>6, "name"=>"Closed", "deleted"=>false, "is_default"=>true}, {"status_id"=>7, "name"=>"testing", "deleted"=>false, "is_default"=>false}, {"status_id"=>8, "name"=>"test new", "deleted"=>false, "is_default"=>false}, {"status_id"=>9, "name"=>"t", "deleted"=>false, "is_default"=>false}, {"status_id"=>10, "name"=>"t1", "deleted"=>false, "is_default"=>false}, {"status_id"=>11, "name"=>"t2", "deleted"=>false, "is_default"=>false}, {"status_id"=>12, "name"=>"t4", "deleted"=>false, "is_default"=>false}, {"status_id"=>13, "name"=>"t5", "deleted"=>false, "is_default"=>false}, {"status_id"=>14, "name"=>"t7", "deleted"=>false, "is_default"=>false}, {"status_id"=>15, "name"=>"t6", "deleted"=>false, "is_default"=>false}, {"status_id"=>16, "name"=>"t10", "deleted"=>false, "is_default"=>false}], "levels"=>nil, "type"=>"dropdown"},{"field_type"=>"default_priority", "id"=>4, "label"=>"Priority", "description"=>"Change priority", "position"=>4, "active"=>true, "required"=>true, "required_for_closure"=>false, "choices"=>[{"id"=>1, "_destroy"=>false, "value"=>"Low"}, {"id"=>2, "_destroy"=>false, "value"=>"Medium"}, {"id"=>3, "_destroy"=>false, "value"=>"High"}, {"id"=>4, "_destroy"=>false, "value"=>"Urgent"}], "levels"=>nil, "type"=>"dropdown"},
     {"field_type"=>"default_impact", "id"=>5, "label"=>"Impact", "description"=>"Change impact", "position"=>5, "active"=>true, "required"=>true, "required_for_closure"=>false, "choices"=>[{"id"=>1, "_destroy"=>false, "value"=>"Low"}, {"id"=>2, "_destroy"=>false, "value"=>"Medium"}, {"id"=>3, "_destroy"=>false, "value"=>"High"}], "levels"=>nil, "type"=>"dropdown"},
     {"field_type"=>"default_risk", "id"=>6, "label"=>"Risk", "description"=>"Change Risk", "position"=>6, "active"=>true, "required"=>true, "required_for_closure"=>false, "choices"=>[{"id"=>1, "_destroy"=>false, "value"=>"Low"}, {"id"=>2, "_destroy"=>false, "value"=>"Medium"}, {"id"=>3, "_destroy"=>false, "value"=>"High"}, {"id"=>4, "_destroy"=>false, "value"=>"Very High"}], "levels"=>nil, "type"=>"dropdown"},
     {"field_type"=>"default_change_type", "id"=>7, "label"=>"Change Type", "description"=>"Change Type", "position"=>7, "active"=>true, "required"=>true, "required_for_closure"=>true, "choices"=>[{"value"=>"Minor", "enabled"=>true, "option_id"=>1}, {"value"=>"Standard", "enabled"=>true, "option_id"=>2}, {"value"=>"Major", "enabled"=>true, "option_id"=>3}, {"value"=>"Emergency", "enabled"=>true, "option_id"=>4}, {"value"=>"Retrospective", "enabled"=>false, "option_id"=>5}, {"value"=>"Significant", "enabled"=>false, "option_id"=>6}, {"value"=>"Pre-approved", "enabled"=>false, "option_id"=>7}, {"value"=>"Normal", "enabled"=>false, "option_id"=>8}], "levels"=>nil, "type"=>"dropdown", "field_options"=>{}, "action"=>"edit"},
     {"field_type"=>"default_group", "id"=>8, "label"=>"Group", "description"=>"Change Group", "position"=>8, "active"=>true, "required"=>false, "required_for_closure"=>false, "choices"=>[{"id"=>19, "_destroy"=>false, "value"=>"aa"}], "levels"=>nil, "type"=>"dropdown"},
     {"field_type"=>"default_agent", "id"=>9, "label"=>"Agent", "description"=>"Assigned To", "position"=>9, "active"=>true, "required"=>false, "required_for_closure"=>false, "choices"=>[{"id"=>7, "_destroy"=>false, "value"=>"Jaahhir +2"}], "levels"=>nil, "type"=>"dropdown"},
     {"field_type"=>"default_description", "id"=>10, "label"=>"Description", "description"=>"Change description", "position"=>10, "active"=>true, "required"=>false, "required_for_closure"=>false, "choices"=>[], "levels"=>nil, "type"=>"paragraph"},
     {"field_type"=>"default_planned_start_date", "id"=>11, "label"=>"Planned Start Date", "description"=>"Planned Start Date", "position"=>11, "active"=>true, "required"=>true, "required_for_closure"=>false, "choices"=>[], "levels"=>nil, "type"=>"date"},
     {"field_type"=>"default_planned_end_date", "id"=>12, "label"=>"Planned End Date", "description"=>"Planned End Date", "position"=>12, "active"=>true, "required"=>true, "required_for_closure"=>false, "choices"=>[], "levels"=>nil, "type"=>"date"},
     {"field_type"=>"default_department", "id"=>13, "label"=>"Company", "description"=>"Select the department, the change belongs to.", "position"=>13, "active"=>true, "required"=>false, "required_for_closure"=>false, "choices"=>[{"id"=>3, "_destroy"=>false, "value"=>"Customer Support"}], "levels"=>nil, "type"=>"dropdown"},
     {"field_type"=>"default_category", "id"=>14, "name"=>"category", "label"=>"Category", "description"=>"Change category", "position"=>14, "active"=>true, "required"=>true, "required_for_closure"=>false, "choices"=>[["Hardware", "Hardware", [["Computer", "Computer", [["Mac", "Mac"], ["PC", "PC"]]], ["Printer", "Printer", []], ["Phone", "Phone", []], ["Peripherals", "Peripherals", [["Router", "Router"], ["Switch", "Switch"], ["Access point", "Access point"], ["Item new", "Item new"]]]]], ["Software", "Software", [["MS Office", "MS Office", []], ["Adobe Reader", "Adobe Reader", []], ["Windows", "Windows", []], ["Chrome", "Chrome", []]]], ["Network", "Network", [["Access", "Access", []], ["Connectivity", "Connectivity", []]]], ["Other", "Other", []], ["Company", "Company", [["Sub Company", "Sub Company", []], ["SUb Sub COmpany", "SUb Sub COmpany", []]]]], "levels"=>[{"id"=>1, "label"=>"Sub-Category", "description"=>"", "level"=>2, "position"=>1, "type"=>"dropdown", "name"=>"sub_category"}], "type"=>"dropdown"}]
  end

  def create_custom_field(module_name, params={})
    c_field = FactoryBot.build("itil_#{module_name}_field".to_sym,
                                label: params[:label] || ('a' + Faker::Lorem.characters(number: 30)), # Append a to avoid starting with number
                                description: Faker::Lorem.sentence(word_count: 2),
                                type: "Itil::#{module_name.camelize}Field",
                                field_type: params[:field_type] || "custom_dropdown",
                                account_id: params[:account_id] || @account.id)
    c_field.name = c_field.label.is_a?(String) ? field_name(c_field.label, @account) : field_name(Faker::Lorem.characters(number: 30), @account)
    c_field.workspace_id = params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    c_field.required = params[:required] if params[:required]
    c_field.position = params[:position] if params[:position]
    c_field.workspace_field_mappings = [Itil::CustomFormFieldWsMapping.new(workspace_id: Workspace.current.display_id)]
    c_field.picklist_values_attributes = params[:picklist_values_attributes] if params[:picklist_values_attributes]
    c_field.save

    if(c_field.field_type == "nested_field")
      create_nested_field_records(module_name, c_field)
    elsif(c_field.field_type == 'custom_dropdown' || c_field.field_type == 'custom_multi_select_dropdown') && !params[:picklist_values_attributes]
      (1..2).each do |num| generate_picklist(c_field.id, "Itil::CustomFormField",num) end
    end
    Workspace.current.safe_send("clear_#{module_name.downcase}_fields_from_cache")
    key = MemcacheKeys.multi_key("all_#{module_name.downcase}_fields".to_sym, @account.id, Workspace.current.display_id)
    MemcacheKeys.delete_from_cache(key)
    c_field
  end

  def create_custom_field_dropdown(module_name, label = 'test_custom_dropdown', choices = ['Get Smart', 'Pursuit of Happiness', 'Armaggedon'], workspace_id = nil)
    field_exists = @account.send("#{module_name}_fields").find_by(name: field_name(label, @account))
    return field_exists if field_exists
    c_field = FactoryBot.build("itil_#{module_name}_field".to_sym,
                                label: label,
                                description: Faker::Lorem.sentence(word_count: 2),
                                type: "Itil::#{module_name.camelize}Field",
                                field_type: 'custom_dropdown',
                                account_id: @account.id)
    c_field.name = c_field.label.is_a?(String) ? field_name(c_field.label, @account) : field_name(Faker::Lorem.characters(number: 30), @account)
    c_field.workspace_id = workspace_id if workspace_id.present?
    c_field.workspace_field_mappings = [Itil::CustomFormFieldWsMapping.new(workspace_id: Workspace.current.display_id)]
    c_field.save

    choices.each_with_index do |ch, i|
      picklist_value = FactoryBot.build(:itil_picklist_value, pickable_id: c_field.id, pickable_type: Itil::CustomFormField,
                          position: i + 1, value: ch, account_id: @account.id)
      picklist_value.save
    end
    Workspace.current.safe_send("clear_#{module_name.downcase}_fields_from_cache")
    c_field
  end

  def create_custom_field_with_ph_ht(module_name, params={})
    label = SafeCustomFieldLabel.generate
    c_field = FactoryBot.build("itil_#{module_name}_field".to_sym,
                                :label => label,
                                :description => Faker::Lorem.sentence(word_count: 2),
                                :type => "Itil::#{module_name.capitalize}Field",
                                :field_type => params[:field_type] || "custom_dropdown",
                                :account_id => @account.id,
                                # :placeholder => params[:placeholder] || "Placeholder for #{label}",
                                # :helptext => params[:helptext] || "Helptext for #{label}"

    )
    c_field.name = field_name(c_field.label,@account)
    c_field.workspace_field_mappings = [Itil::CustomFormFieldWsMapping.new(workspace_id: Workspace.current.display_id)]
    c_field.save

    if(c_field.field_type == "nested_field")
      create_nested_field_records(module_name, c_field)
    elsif(c_field.field_type == "custom_dropdown")
      (1..2).each do |num| generate_picklist(c_field.id, "Itil::CustomFormField",num) end
    end
    Workspace.current.safe_send("clear_#{module_name.downcase}_fields_from_cache")
    c_field
  end

  def create_nested_field_records(module_name, cf)
    (2..3).each do |num|
      # Same as ItilFieldsHelper: avoid scoped `custom_form_field` load during save callbacks.
      nested_field = cf.nested_fields.build(
        account_id: @account.id,
        workspace_id: cf.workspace_id,
        label: 'a' + Faker::Lorem.characters(number: 30), # Append a to avoid starting with number
        level: num
      )
      nested_field.name = field_name(nested_field.label, @account)
      nested_field.save
    end
    n_value = generate_picklist(cf.id, "Itil::CustomFormField",1)
    p_value = generate_picklist(n_value.id, "Itil::PicklistValue",1)
    (1..2).each do |num| generate_picklist(p_value.id, "Itil::PicklistValue", num) end
    n_value = generate_picklist(cf.id, "Itil::CustomFormField",2)
    p_value = generate_picklist(n_value.id, "Itil::PicklistValue",1)
    (1..2).each do |num| generate_picklist(p_value.id, "Itil::PicklistValue", num) end
    Workspace.current.safe_send("clear_#{module_name.downcase}_fields_from_cache")
  end

  def generate_picklist(p_id, p_type, pos)
    picklist_value = FactoryBot.build(:itil_picklist_value, :pickable_id => p_id, :pickable_type => p_type,
                          :position => pos,:value =>Faker::Lorem.characters(number: 30), :account_id => @account.id)
    picklist_value.save
    picklist_value
  end

  #code duplicated from flexifield_spec.rb, to avoid conflicts with Freshdesk
  CUSTOM_FIELDS = {
    :nested_field => { :field_type=>"nested_field", :label=>"Dependent 1 #{Faker::Name.name}", :label_in_portal=>"Dependent1", :description=>"", :position=>211, :active=>true, :required=>false, :required_for_closure=>false, :visible_in_portal=>true, :editable_in_portal=>true, :required_in_portal=>false, :field_options=>nil, :type=>"dropdown", :choices=>[["category 1", "category 1", [["subcategory 1", "subcategory 1", [["item 1", "item 1"], ["item 2", "item 2"]]], ["subcategory 2", "subcategory 2", [["item 1", "item 1"], ["item 2", "item 2"]]], ["subcategory 3", "subcategory 3", []]]], ["category 2", "category 2", [["subcategory 1", "subcategory 1", [["item 1", "item 1"], ["item 2", "item 2"]]]]]], 
                      :levels=>[{"id"=>3, "label"=>"Dependent 2 #{Faker::Name.name}", "label_in_portal"=>"Dependent2", "description"=>"", "level"=>2, "position"=>212, "type"=>"dropdown"}, {"id"=>4, "label"=>"Dependent 3 #{Faker::Name.name}", "label_in_portal"=>"Dependent3", "description"=>"", "level"=>3, "position"=>113, "type"=>"dropdown"}] },
    :dropdown => { :field_type=>"custom_dropdown", :label=>"Dropdown #{Faker::Name.name}", :label_in_portal=>"Dropdown", :description=>"", :position=>214, :active=>true, :required=>false, :required_for_closure=>false, :visible_in_portal=>true, :editable_in_portal=>true, :required_in_portal=>false, :choices=>[["First Choice", "First Choice"], ["Second Choice", "Second Choice"]], :levels=>nil, :field_options=>nil, :type=>"dropdown" },
    :text => {:type=>"text", :field_type=>"custom_text", :label=>"Single Line Text #{Faker::Name.name}", :label_in_portal=>"Single Line Text", :description=>"", :position=>215, :active=>true, :required=>false, :required_for_closure=>false, :visible_in_portal=>true, :editable_in_portal=>true, :required_in_portal=>false, :id=>nil, :choices=>[], :levels=>[]},
    :number => {:type=>"number", :field_type=>"custom_number", :label=>"Number #{Faker::Name.name}", :label_in_portal=>"Number", :description=>"", :position=>216, :active=>true, :required=>false, :required_for_closure=>false, :visible_in_portal=>true, :editable_in_portal=>true, :required_in_portal=>false, :id=>nil, :choices=>[], :levels=>[]},
    :paragraph => {:type=>"paragraph", :field_type=>"custom_paragraph", :label=>"Paragraph #{Faker::Name.name}", :label_in_portal=>"Paragraph", :description=>"", :position=>217, :active=>true, :required=>false, :required_for_closure=>false, :visible_in_portal=>true, :editable_in_portal=>true, :required_in_portal=>false, :id=>nil, :choices=>[], :levels=>[]},
    :checkbox => {:type=>"checkbox", :field_type=>"custom_checkbox", :label=>"Checkbox #{Faker::Name.name}", :label_in_portal=>"Checkbox", :description=>"", :position=>218, :active=>true, :required=>false, :required_for_closure=>false, :visible_in_portal=>true, :editable_in_portal=>true, :required_in_portal=>false, :id=>nil, :choices=>[], :levels=>[]}
  }

  def create_ticket_custom_fields types
    @invalid_fields = []
    types.each do |type|
      create_field(CUSTOM_FIELDS[type.to_sym].dup, @account)
      if @invalid_fields.present?
        Rails.logger.debug @invalid_fields.inspect
        raise "Error creating ticket fields for Wf::Filter functionality testing
              Invalid Fields #{@invalid_fields.inspect}"
      end
    end
  end

  def create_itil_custom_report(params = {}, group = nil)
    test_c_report = FactoryBot.build(:itil_custom_report,
      name: params[:name] || "#{Faker::Lorem.words(number: 10).join(" ")}-#{(Time.zone.now.to_f*1000).to_i}",
      description: params[:description] || Faker::Lorem.paragraph,
      account_id:  @account.id,
      module_type: params[:module_type] || 3,
      user_id: params[:user_id] || add_agent(@account).id,
      is_default: params[:is_default] || 0,
      modified: params[:modified] || 0,
      filter_hash: params[:filter_hash] || [{:name=>"created_at", :fieldtype=>"default_report_date", :operator=>"time_period", :value=>"2"}],
      chart_metrics: params[:chart_metrics] || [{:chart_type=>1}, {:x_axis=>{:field_type=>2, :field_name=>"status"}}, {:y_axis=>{:field_type=>1, :field_name=>"change_id", :aggregate=>"count"}}],
      attributes_list: params[:attributes_list] || [{:name=>"display_id", :label=>"Change ID", :field_type=>"rs_display_id"}, {:name=>"status", :label=>"Status", :field_type=>"default_status", :nested_fields=>[]}, {:name=>"priority", :label=>"Priority", :field_type=>"default_priority", :nested_fields=>[]}, {:name=>"impact", :label=>"Impact", :field_type=>"default_impact", :nested_fields=>[]}, {:name=>"risk", :label=>"Risk", :field_type=>"default_risk", :nested_fields=>[]}]
    )
    test_c_report.save
    test_c_report
  end

  def clear_ws_itil_field_cache(workspace, module_type = :change)
    workspace.safe_send("#{module_type}_fields").reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Itil::#{module_type.capitalize}Field", workspace_id: workspace.display_id)
    workspace.safe_send("clear_#{module_type}_cache_variables")
    workspace.safe_send("clear_#{module_type}_fields_from_cache")
  end

  private

  def get_itil_field_choices(field)
    case field.field_type
      when "nested_field" then
        field.nested_choices_hash
      when "default_category" then
        field.nested_choices_hash
      when "default_status" then
        field.status_values(module_name)
      else
        field.choices(nil, true)
    end
  end

  def itil_formserv_fields(module_name, local_workspace_fields)
    form = local_workspace_fields ? Workspace.current.send("workspace_#{module_name}_form") : @account.send("global_#{module_name}_form")
    form.fields.map do |field|
      {
        field_type: field.field_type,
        id: field.id,
        name: field.name,
        type: field.dom_type,
        label: field.label,
        description: field.description,
        position: field.position,
        active: field.visible,
        required: field.required,
        required_for_closure: field.required_for_closure,
        choices: [],
        levels: []
      }
    end
  end
end