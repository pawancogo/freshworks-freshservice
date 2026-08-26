module TicketTemplateHelper

  def create_sample_tkt_templates
    @groups = []
    3.times { @groups << create_group(@account) }
    @all_agents_template = create_tkt_template({:name => "Template - All agents",:account_id => @account.id,
      :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}})
    @user_template = create_personal_tkt_template(@agent.id)
    @grps_template = create_tkt_template({:name => "Template - Multiple Groups",:account_id => @account.id,
      :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],:group_ids=>[@groups[0].id]}})
  end

  def create_tkt_template options
    options.permit! if options.is_a?(ActionController::Parameters)
    tkt_template = FactoryBot.build(:ticket_templates, name: "#{options[:name]}-#{Faker::Lorem.words(number: 3).join}", description: Faker::Lorem.sentence(word_count: 2),
                          template_data: {subject: 'sample tkt', status: '2', ticket_type: 'Lead', priority: '1', product_id: '' }, account_id: options[:account_id])
    tkt_template.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    (options[:attachments] || []).each do |att|
      tkt_template.attachments.build(:content => att[:resource],:description => Faker::Lorem.characters(number: 10),:account_id => tkt_template.account_id)
    end
    tkt_template.cmdb_requests_attributes = options[:cmdb_requests_attributes] if options.key?(:cmdb_requests_attributes)
    tkt_template.template_data.merge!(options[:template_data]) if options[:template_data]
    tkt_template.save(:validate => false)
    accessible = tkt_template.create_accessible(:access_type => options[:accessible_attributes][:access_type])
    if (options[:accessible_attributes][:access_type] == Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups])
      accessible.create_group_accesses(options[:accessible_attributes][:group_ids])
    elsif (options[:accessible_attributes][:access_type] == Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users])
      accessible.create_user_accesses(options[:accessible_attributes][:user_ids])
    end
    tkt_template.update_es_index
    tkt_template
  end

  def create_tkt_template_with_visibility_all(options: {})
    create_tkt_template({ name: options[:name] || "Testing Ticket Template", account_id: @account.id, workspace_id: options[:workspace_id], accessible_attributes: { access_type:  Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] } })
  end

  def create_tkt_template_with_visibility_groups(group_ids)
    create_tkt_template({ name: "Testing Ticket Template", account_id: @account.id, accessible_attributes: { access_type:  Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],  group_ids: group_ids} })
  end

  def create_personal_tkt_template agent_id
    create_tkt_template({:name => "Template - Only Me",:account_id => @account.id,
      :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users],:user_ids=>[agent_id]}})
  end

  def create_ticket_fields
    tkt_custom_field_params.each do |params|
        
      flexifield_def_entry = FactoryBot.build(
                                                :flexifield_def_entry,
                                                flexifield_def_id: @account.flexi_field_defs.find_by(name: "Ticket_#{@account.id}").id,
                                                flexifield_alias: "#{params[:name]}_#{@account.id}",
                                                flexifield_name: params[:ff_name],
                                                flexifield_coltype: params[:ff_coltype],
                                                account_id: @account.id
                                              )
      flexifield_def_entry.save
      custom_field = FactoryBot.build( :ticket_field, :account_id => @account.id,
                                                   :name => "#{params[:name]}_#{@account.id}",
                                                   :field_type => params[:type],
                                                   :flexifield_def_entry_id => flexifield_def_entry.id)
      custom_field.save
    end
  end

  def tkt_custom_field_params
    [
      { :type => "custom_number", :ff_name => "ff_int07", :ff_coltype => "number", :name=> "serial_number" },
      { :type => "custom_text", :ff_name => "ffs_07", :ff_coltype => "text", :name=> "branch" },
      { :type => "custom_paragraph", :ff_name => "ff_text07", :ff_coltype => "paragraph", :name=> "additional_info" },
      { :type => "custom_date", :ff_name => "ff_date07", :ff_coltype => "date", :name=> "date" },
      { :type => "custom_decimal", :ff_name => "ff_decimal07", :ff_coltype => "decimal", :name=> "average" },
      { :type => "custom_checkbox", :ff_name => "ff_boolean07", :ff_coltype => "checkbox", :name=> "availability" }
    ]
  end
end