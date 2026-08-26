# encoding: utf-8
# frozen_string_literal: true

module Ticket::Mobile::Controllers

  include ::Ticket::TicketsFilter
  include ApiFormFieldMethods

  def ticket_props
    is_new =  params[:id].nil? 
    item = @item || current_account.tickets.exclude_archived_ws.find_by(display_id: params[:id]) unless params[:id].nil?
    item ||= ticket_templates_mapping unless params[:template_id].nil?
    fields = []
    workspace = current_ws_context
    all_fields = fetch_tickets(is_new, params[:filter], workspace)
    all_fields.each do |field|
      next if field.section_field?
      if field.visible_in_view_form? || is_new   
        field_hash = getField(field, item)        
        ticket_field = field_hash["ticket_field"]
        #For Agent Field     
        ticket_field[:agent_groups] = agent_group_map(workspace) if field.field_type.eql?("default_agent")
        #Dynamic Sections          
        ticket_field[:sections] = sectionFields(field,item) if field.has_section?
        fields.push(field_hash)
        #populating cc field
        if ( is_new and
            ( field.dom_type.eql?("requester") || ( field.dom_type.eql?('email') && field.portal_cc_field? ) ) )
          add_cc_field(fields,field)
        end
      end
    end
   if Workspace.multi_workspace_mode?
     ws_field = Account.current.memoized_all_ticket_fields_by_name['workspace_id']
     field_choices = getField(ws_field, item)
     field_choices["ticket_field"][:workspace_choices].delete_if { |x| x[:id].eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) } # for ticket new page, global ws choices shouldn't be populated
     fields.insert(0, field_choices)
   end
   load_tags(fields)
	 return fields
  end

  def load_tags(fields)
    return if @template.nil? || @template.template_data['tags'].nil?
    tags_hash = { ticket_field: {
        id: 0,
        name: 'tags',
        field_type: 'tags',
        domtype: 'tags',
        field_name: 'tags',
        label: I18n.t('ticket_fields.fields.tags'),
        label_in_portal: I18n.t('ticket_fields.fields.tags'),
        helpdesk_tags: I18n.t('ticket_fields.fields.tags'),
        tags: @template.template_data['tags'].split(',')
      }
    }
    fields.push(tags_hash)
  end

  def sectionFields field, item

    sectionsList = []

    #For each section in Dynamic Form    
    field.picklist_values.includes(:section =>[:section_fields =>[:base_field]]).each do |picklist|
     
      section = {}
      section[:name] = picklist.value            
      next if picklist.section.blank?   

      #For each Field in each Section
      picklist_section_fields = picklist.section_ticket_fields
      # For esm accounts, fetch the section fields by workspace, instead of fetching all fields
      workspace_id = item&.workspace_id || (params && params['workspace_id']) || Workspace.mode_based_workspace_id
      picklist_section_fields = picklist_section_fields.select { |f| f.workspace_id == workspace_id.to_i }
      section[:fields] = picklist_section_fields.map { |field| getField(field, item) }
      sectionsList.push(section)
    end
    sectionsList
  end 

#return Field object with properties needed for Mobile 
def getField field, item
    field_value = item.field_value(field.field_name, :mobile) if !item.nil? && field.field_type != "custom_content"
    field_value = field_value&.to_date if field.date_only?
    dom_type    = (field.field_type.eql?("default_source") ? "dropdown" : field.dom_type)
    dom_type = "dropdown_blank" if field.field_type.eql?("nested_field")
    is_nested_field = Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)
    translated_nested_levels_field = field.translated_nested_levels if is_nested_field
    if field.field_type == "custom_content"
      field_value = CGI.unescapeHTML(field.field_options["content_details"]) if field.field_options["content_details"].present?
    end
    if(is_nested_field && !item.nil?)
      field_value = {}
      translated_nested_levels_field.each do |ff|
        field_value[(ff[:level] == 2) ? :subcategory_val : :item_val] = item.send(ff[:name])
      end
      field_value.merge!({category_val: item.send(field.field_name)})
    end   
    field_hash = field.as_json()
    ticket_field = field_hash["ticket_field"].symbolize_keys!
    ticket_field[:nested_choices] = is_nested_field ? field.translated_nested_choices_mobile : []
    ticket_field[:nested_levels]  = is_nested_field ? translated_nested_levels_field : nil
    ticket_field[:field_value] = field_value
    workspace = item.nil? ? current_ws_context : item.workspace
    if field.field_type.eql?("default_agent")
       ticket_field[:choices] = workspace.technicians.select("users.id, name, #{User.last_name}").collect { |c| [c.name, c.id] }
    elsif field.field_type.eql?("default_group")
        ticket_field[:choices] = workspace.groups_from_cache.collect { |c| [CGI.escapeHTML(c.name), c.id] }
    elsif field.field_type.eql?("default_department")
       ticket_field[:searchable] = department_search_enabled?
        if ticket_field[:searchable]
          department = item&.department
          ticket_field[:choices] = department.nil? ? [] : [[department.name, department.id]]
        end
    elsif field.field_type == 'default_ticket_type'
      ticket_field[:choices] = Workspace.ticket_types(workspace).collect { |tt| [tt.value, tt.value] }
    else
       ticket_field[:choices] = field.translated_choices_mobile
       ticket_field[:workspace_choices] = ticket_field.delete(:choices) if field.field_type.eql?("default_workspace")

      # add the deleted source into the retrieved list
      if !item.nil? && field.field_type.eql?("default_source")
        ticket_field[:choices] << [Helpdesk::TicketSource.sources_key_by_name[item.source], item.source] if ticket_field[:choices].map{|elem| elem[1]}.exclude?(item.source)
      elsif field&.all_lookup_field? && LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source].eql?(:locations)
        @location_tree ||= location_tree_choice(Account.current.cmdb_locations.select(:id, :name, :ancestry).arrange(order: :name))
        ticket_field[:location_choices] = @location_tree # using location_choices key, instead of choices as location_choices -> array of objects and choices -> array of arrays.
      end
    end
    ticket_field[:domtype] = dom_type
    ticket_field[:is_default_field] = field.is_default_field?
    ticket_field[:field_name] = field.field_name 
    ticket_field[:label] = field.default? ? I18n.t("ticket_fields.fields.#{field.name.downcase}") : CGI.unescapeHTML(CustomTranslate.label(field.label))
    ticket_field[:label_in_portal] = (field.default? && field.label_in_portal.present?) ? I18n.t("ticket_fields.fields.#{field.label_in_portal.downcase}", default: field.label_in_portal) : CGI.unescapeHTML(CustomTranslate.label(field.label_in_portal))
    field_hash
end 

  def top_view
      dynamic_views = scoper_user_filters.map { |i| {:id => i[:id], :name => i[:name], :default => false} }
      default_views = ::Ticket::TicketsFilter.default_views
      default_views.delete_if { |h| h[:id].eql?('archived_tickets') && is_native_mobile? }
      [].concat(default_views).concat(dynamic_views)
  end
    
  def get_summary_count
      summary_count_array = [
        { :id => "overdue",    :value => filter_count(:overdue, true),      :name => t("helpdesk.dashboard.summary.overdue")},
        { :id => "open",       :value => filter_count(:open, true),         :name => t("helpdesk.dashboard.summary.open")},
        { :id => "on_hold",    :value => filter_count(:on_hold, true),      :name => t("helpdesk.dashboard.summary.on_hold")},
        { :id => "due_today",  :value => filter_count(:due_today, true),    :name => t("helpdesk.dashboard.summary.due_today")},
        { :id => "new",        :value => filter_count(:new, true),          :name => t("helpdesk.dashboard.summary.unassigned")}
      ]
      summary_count_array;
  end

  def get_filter_data
    filter_info = []
    dep_search_enabled = department_search_enabled?
    @show_options.each do |c_hash|      
      if c_hash[:name].eql?("department") && dep_search_enabled
        field_options = (fetch_department_by_ids @current_options["department_id_value"]&.split(','))&.map { |x| { id: x[:id], value: x[:name] } }
      elsif c_hash[:name].eql?("tags")
        field_options = @current_options["helpdesk_tags.name"]&.split(',')&.map { |x| { id: x, value: x } }
      elsif c_hash[:name].eql?("Workspace")
        field_options = c_hash[:options]&.map { |x| { id: x[1] || x.id, value: CustomTranslate.label(x[0]) || x.name } }.sort_by { |obj| obj[:id] }
        field_options.prepend(id: Account.current.global_workspace_from_cache.display_id, value: Account.current.global_workspace_from_cache.name)
      else
        field_options = c_hash[:options]&.map { |x| { id: x[0] || x.id, value: CustomTranslate.label(x[1]) || x.name } }
      end
      field_info = { label: CustomTranslate.label(get_field_label(c_hash)).capitalize, name: c_hash[:condition], container: c_hash[:container],
       options: field_options, ff_name: c_hash[:ff_name], operator: c_hash[:operator] }
      if c_hash[:nested_fields]
        selected_val = []
        selected_val.push(@current_options[c_hash[:condition].to_s])
        c_hash[:nested_fields].each{ |arr| selected_val.push(@current_options[arr[:condition]&.to_s]) } if selected_val.present?
        field_info.merge!({ nested_fields: c_hash[:nested_fields], nested_choices: inverse_nested_choice(c_hash[:options]) })
      elsif c_hash[:name].eql?("created_at")
        selected_val = @current_options[c_hash[:condition].to_s].to_s.split("-").collect { |x| x.strip }
      else
        selected_val = @current_options[c_hash[:condition].to_s].to_s.split(",")
      end
        field_info.merge!(c_hash[:name].eql?("department") && dep_search_enabled ||  c_hash[:name].eql?("tags") ? { searchable: true }  : {})
        filter_info.push(field_info.merge({ selected_val: selected_val.collect! {|val| val.to_s.gsub("$$$",","); val}.compact }))
    end
    filter_info
  end


  private
    def inverse_nested_choice(array)
      array.each do |data|
        if data.kind_of?(Array) && data.length > 1 && !data[0].kind_of?(Array) && !data[1].kind_of?(Array)
          data[0], data[1] = data[1], data[0]
        end
        if data.kind_of?(Array)
          inverse_nested_choice(data)
        end
      end
    end

    def add_cc_field fields, field
      if current_user.agent? || (field.portal_cc_field? && ( field.all_cc_in_portal?  || current_user.departments.present?))
        cc_field = {
          :field_value => "",
          :domtype => field.dom_type,
          :nested_choices => [],
          :nested_levels => nil,
          :choices => [],
          :is_default_field => true,
          :field_name => "cc_emails",
          :label => "Cc ",
          :label_in_portal => "Cc ",
          :is_cc_field => true 
        } 
        cc_field[:field_options] = field.field_options unless current_user.agent?
        fields.push(:ticket_field => cc_field)
      end
    end

  def custom_search_fields
    fields = [ :default_status, :default_priority]
    fields.concat([:default_urgency, :default_impact]) if current_account.features_included?(:priority_matrix) && current_account.urgency_impact_present?
    fields
  end

  def ticket_templates_mapping
    @template  = current_account.ticket_templates.find_by(id: params[:template_id])
    @template  = nil unless @template and @template.visible_to_me?
    
    ticket = current_account.tickets.new
    ticket.build_tkt_and_othr_assns
    
    if @template.present?
      ticket.workspace_id = @template.workspace_id
      @all_attachments = @template.attachments
      ticket.ticket_field_values = @template.template_data
      ticket.ticket_body.description_html = @template.data_description_html
    end
    ticket
  end

  def agent_group_map(workspace)
    result = []
    resultset = workspace.users.userid_groupid_map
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
        :agent_id => key,
        :group_ids => value
      })
    end
    result
  end

  def current_ws_context
    if params[:id].present?
      tkt = @item || current_account.tickets.find_by(display_id: params[:id])
      return current_mobile_context(tkt.workspace_id)
    elsif params[:template_id].present?
      template = current_account.ticket_templates.find_by(id: params[:template_id])
      return current_mobile_context(template.workspace_id)
    elsif params[:workspace_id].present? || Workspace.single_workspace_mode
      return current_mobile_context(params[:workspace_id])
    else
      return current_account
    end
  end
  #Method overwritten in ITIL. Needed is_new parameter there.

  def fetch_tickets(is_new, filter, workspace)
    if current_user.agent?
      filter ? current_account.optimised_ticket_fields_scoper.where(field_type: custom_search_fields) : current_portal.optimised_ticket_fields_scoper(workspace: workspace)
    elsif !is_new
      current_portal.optimised_ticket_fields_scoper(scope: :customer_visible, workspace: workspace).reject { |f| !f.visible_in_view_form? }
    else
      current_portal.customer_editable_ticket_fields(workspace: workspace)
    end
  end

  def current_mobile_context(ws_id)
    Account.current.workspaces_from_cache_by_display_ids.fetch(ws_id.to_i, Account.current.workspaces_from_cache_by_display_ids[Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]).make_current
  end
end
