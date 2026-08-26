# frozen_string_literal: true
# encoding: utf-8
module Search::TicketSearch
  def show_options ( column_order = TicketConstants::DEFAULT_COLUMNS_ORDER,
   columns_keys_by_token = TicketConstants::DEFAULT_COLUMNS_KEYS_BY_TOKEN,
    columns_option = TicketConstants::DEFAULT_COLUMNS_OPTIONS)
      @show_options ||= begin
      defs = []
      i = 0
      defs = default_fields(column_order,columns_keys_by_token, columns_option,defs, i)
      i = defs.size
      if Account.current.features_included?(:default_category)
        defs = default_category_field(defs,i) 
        i = defs.size
      end
      defs = custom_dropdown_fields(['custom_dropdown_fields_from_cache', {exclude_archived: true}], defs, i)
      i = defs.size
      defs = custom_nested_fields('nested_ticket_fields', ['nested_fields_from_cache', {exclude_archived: true}], 'flexifield_def_entry', defs, i)
      defs
    end
  end
  
  def default_fields(column_order,columns_keys_by_token,columns_option, defs ,i )
    column_order.each do |name|
      next if name.eql?(:workspace_id) && Workspace.single_workspace_mode
        cont = columns_keys_by_token[name]
        defs.insert(i,{ get_op_list(cont).to_sym => cont  , 
                        :condition => name , 
                        :name => columns_option[name], 
                        :container => cont,     
                        :operator => get_op_list(cont), 
                        :options => get_default_choices(name), 
                        :value => "", 
                        :f_type => :default, 
                        :ff_name => "default",
                        label: Helpdesk::TicketField.customised_labels_for_default_fields[name] || columns_option[name]
                        })
        i = i+ 1
    end
    defs
  end

  def default_category_field(defs, i, mod_fields="ticket_fields" ,nested_fields="nested_ticket_fields")
    parent_field = Account.current.send(mod_fields).category_field
    nested_fields = parent_field.send(nested_fields)
    construct_nested_field_hash defs, i, nested_fields, parent_field
  end

  def custom_dropdown_fields(dropdown_fields, defs, i)
    result = dropdown_fields.is_a?(Array) ? workspace.send(dropdown_fields[0],**dropdown_fields[1]) : workspace.send(*dropdown_fields)
    result.each do |col|
        defs.insert(i,{get_op_from_field(col).to_sym => get_container_from_field(col),
                        :condition => get_id_from_field(col).to_sym ,
                        :name => col.label , 
                        :container => get_container_from_field(col),     
                        :operator => get_op_from_field(col), 
                        :options => get_custom_choices(col), 
                        :value => "", 
                        :ff_name => col.name
                      })
        i = i+ 1     
      end 
    defs
  end

  def custom_lookup_fields(defs, position)
    workspace.memoized_change_lookup_fields.each do |_key, col|
        defs.insert(position, {get_op_from_field(col).to_sym => get_container_from_field(col),
                        condition: get_id_from_field(col).to_sym ,
                        name: col.label,
                        container: get_container_from_field(col),
                        operator: get_op_from_field(col),
                        options: get_custom_choices(col),
                        value: "",
                        ff_name: col.name,
                        field_type: col.field_type,
                        datasource: col.field_options[:data_source]
                      })
        position = position + 1
      end
    defs
  end

  def custom_nested_fields(nested_fields, cache_nested_field, nested_field_table, defs, i)
      result = cache_nested_field.is_a?(Array) ?  workspace.send(cache_nested_field[0],**cache_nested_field[1]) : workspace.send(*cache_nested_field)
    result.each do |col|
      nest_fields = ("nested_ticket_fields".eql?(nested_fields) ? col.send(nested_fields).includes(nested_field_table.to_sym).all : col.send(nested_fields))
      construct_nested_field_hash defs, i, nest_fields, col
    end
    defs
  end

  def construct_nested_field_hash(defs, i, nest_fields, par_field)
      nested_fields_array = []
      
      nest_fields.each do |nested_col|
        nested_fields_array.push({get_op_list('dropdown').to_sym => 'dropdown',
                            :condition => get_id_from_field(nested_col).to_sym ,
                            :name => nested_col.is_default_field? ? (I18n.t("search.fields.#{nested_col.name}", default: nested_col.label)) : CustomTranslate.label(nested_col.label),
                            :container => 'dropdown',     
                            :operator => get_op_list('dropdown'), 
                            :options => [], 
                            :value => "" , 
                            :field_type => "nested_field", 
                            :ff_name => nested_col.name
                          })     
      end

      defs.insert(i,{get_op_from_field(par_field).to_sym => get_container_from_field(par_field),
                      :condition => get_id_from_field(par_field).to_sym, 
                      :name => par_field.label,
                      :container => get_container_from_field(par_field), 
                      :operator => get_op_from_field(par_field), 
                      :options => par_field.translated_nested_choices,
                      :value => "" , 
                      :field_type => "nested_field", 
                      :field_id => par_field.id, 
                      :nested_fields => nested_fields_array, 
                      :ff_name => par_field.name
                    })
      i = i+ 1
    defs
  end
  
  def get_id_from_field(tf)
    if [:category, :sub_category, :item_category].include?(tf.name.to_sym)
      tf.name
    elsif tf.field_type === 'custom_lookup' || tf.global_field?
      "helpdesk_ticket_additional_data.#{tf.prefered_ff_col}"
    else
      "flexifields.#{tf.workspace.flexifields_names_from_cache[tf.name.to_sym]}"
    end
  end
  
  def get_container_from_field(tf)
    tf.field_type.gsub('custom_', '').gsub(/^nested_field|default_category|lookup|multi_lookup|multi_select_dropdown$/, 'dropdown').gsub(/checkbox$/, 'boolean').gsub(/date$/, 'time').gsub(/^number|decimal$/, 'numeric')
  end

  def fetch_departments
    departments = WorkspaceStrategies::Scoper::Base.new(mod: :departments, workspace: workspace).call
    departments.collect { |dept| [dept.id, CGI.unescapeHTML(dept.name)] }
  end
  
  def get_op_from_field(tf)
    get_op_list(get_container_from_field(tf))    
  end
  
  def get_op_list(name)
    containers = Wf::Config.data_types[:helpdesk_tickets][name]
    container_klass = Wf::Config.containers[containers.first].constantize
    container_klass.operators.first   
  end

  def get_field_operator(tkt_field, field_op_hash)
    field_op_hash[get_id_from_field(tkt_field)] || get_op_from_field(tkt_field)
  end
  
  def get_custom_choices(tf)
    choice_array = tf.choices
  end

  def fetch_responder_or_owner
    agents = []
    agents.push([0, I18n.t("helpdesk.tickets.add_watcher.me")])
    current_context = Workspace.bound_identifier(workspace)
    agents.concat(current_context.agents_from_cache.collect { |au| [au.user.id, au.user.name_with_suffix] })
    agents.concat(current_context.deactivated_agents_from_cache.collect { |au| [au.user.id, au.user.deactivated_name] })
    agents.push([-1, I18n.t("filter_options.unassigned") ])
    return agents
  end

  def fetch_groups
    groups = []
    groups.push([0, I18n.t('filter_options.mygroups') ])
    runtime_scope = (workspace.is_a?(Workspace) && workspace.global_workspace?) ? :account : nil
    all_groups = WorkspaceStrategies::Scoper::Base.new(mod: :groups, workspace: workspace, runtime_scope: runtime_scope).call
    ws_ids = Account.current.workspaces_from_cache_by_display_ids.keys
    all_groups = all_groups.select { |group| ws_ids.include?(group.workspace_id) }
    groups.concat(all_groups.collect { |g| [g.id, CGI.unescapeHTML(g.name)] })
    groups.push([-1, I18n.t("filter_options.unassigned") ])
    return groups
  end

  def fetch_requesters
    if @requester_id_param
      requester_id = @requester_id_param.lines.to_a
    elsif @current_options && @current_options.has_key?("requester_id")
      requester_id = @current_options["requester_id"].split(',')
    end
    @selected_requesters = Account.current.all_users.find(requester_id) if requester_id
    return @selected_requesters || [[1,""]]
  end

  def fetch_workspaces(mod)
    workspaces = Workspace.dropdown_choices_by_privilege("view_#{mod.pluralize}".to_sym)
    workspaces.insert(0, [I18n.t('js_translations.workspace.all_workspaces'), Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, { 'data-logo-url' => AssetHelper.cdn_url('workspace/all-workspaces.svg'), 'data-logo-present' => true, 'data-logo-id' => '' }])
    workspaces
  end

  # [[]] Used in tags and department (when search enabled) to avoid query while loading the page.
  def get_default_choices(criteria_key)
    if criteria_key == TicketConstants::DEPARTMENT_ID_COLUMN
      return Account.current.department_search_enabled? ? [[]] : fetch_departments
    elsif criteria_key == :urgency && Account.current.urgency_impact_present?
      return TicketConstants.urgency_list_array
    elsif criteria_key == :impact && Account.current.urgency_impact_present?
      return TicketConstants.impact_list_array
    elsif criteria_key == :status
      statuses = [[0, I18n.t("filter_options.unresolved")]]
      return statuses.concat(Helpdesk::TicketStatus.status_names_from_cache(Account.current))
    elsif criteria_key == :ticket_type
      return Workspace.ticket_types(workspace).collect { |tt| [tt.value, I18n.t("ticket_list_view.value_labels.#{tt.value}", default: tt.value)] }
    elsif criteria_key == :source
      return Helpdesk::TicketSource.active_sources_key_by_name.to_a
    elsif criteria_key == :priority
      return TicketConstants.priority_list.sort
    elsif criteria_key == :responder_id
      return fetch_responder_or_owner
    elsif criteria_key == :group_id
      return fetch_groups
    elsif criteria_key == :due_by
       return TicketConstants.due_by_list
    elsif criteria_key == :frDueBy
      return TicketConstants.fr_due_by_list  
    elsif criteria_key == "helpdesk_tags.name"
       return [[]]
    elsif criteria_key == :requester_id
      return fetch_requesters
    elsif criteria_key == :created_at
      return TicketConstants.created_within_list
    elsif criteria_key == :planned_start_date || criteria_key == :planned_end_date
      return TicketConstants.planned_date_within_list
    elsif criteria_key == :workspace_id
      return Workspace.dropdown_choices_by_privilege(:manage_tickets, false, true)
    end
    []
  end

  def workspace
    @curr_workspace || Account.current
  end

end
