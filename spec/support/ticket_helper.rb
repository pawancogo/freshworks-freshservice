module TicketHelper
  include Ticket::TicketFieldsSpecHelper
  include WorkspaceHelper

  MSF_VIR_COL_PREFIX = {ticket: 'mstf_'}
  def build_ticket(params = {}, group = nil)
    requester_id = params[:requester_id] #|| User.find_by_email("rachel@freshdesk.com").id
    unless requester_id
      user = add_new_user(@account, skip_user_activation_email: params[:skip_user_activation_email])
      requester_id = user.id
    end
    cc_emails = params[:cc_emails] || []
    fwd_emails = params[:fwd_emails] || []
    subject = params[:subject] || Faker::Lorem.words(number: 10).join(" ")
    account_id =  group ? group.account_id : @account.id
    test_ticket = FactoryBot.build(:ticket, status: params[:status] || 2,
                                         email: params[:email] || nil,
                                         display_id: params[:display_id],
                                         requester_id:  requester_id,
                                         subject: subject,
                                         responder_id: params[:responder_id],
                                         source: params[:source] || 2,
                                         cc_email: Helpdesk::Ticket.default_cc_hash.merge(cc_emails: cc_emails, reply_cc: cc_emails.dup, tkt_cc: cc_emails.dup, fwd_emails: fwd_emails),
                                         created_at: params[:created_at],
                                         account_id: account_id,
                                         category: params[:category],
                                         sub_category: params[:sub_category],
                                         item_category: params[:item_category],
                                         custom_field: params[:custom_field],
                                         ticket_type: params[:ticket_type] || "Incident",
                                         priority: params[:priority] || 1,
                                         spam: params[:spam] || false,
                                         deleted: params[:deleted] || false,
                                         planned_start_date: params[:planned_start_date],
                                         planned_end_date: params[:planned_end_date],
                                         planned_effort: params[:planned_effort],
                                         sync_wlm: params[:sync_wlm])
    test_ticket[:workspace_id] = params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    test_ticket.build_ticket_body(description: params[:description] || Faker::Lorem.paragraph)
    test_ticket.status_page_ref_id = params[:status_page_ref_id].to_i if @account.features_included?(:status_page) && params[:status_page_ref_id]
    test_ticket.group_id = group ? group.id : nil
    test_ticket.department_id = params[:department_id] ? params[:department_id] : nil
    test_ticket.deleted = params[:deleted] if params[:deleted]
    test_ticket.updated_at = params[:updated_at]
    test_ticket.dex_asset_name = params[:dex_asset_name] if params[:dex_asset_name]
    test_ticket
  end

  def create_ticket(params = {}, group = nil)
    ticket = build_ticket(params, group)
    if params[:attachments]
      attachment = ticket.attachments.build(content: params[:attachments][:resource],
                                            description: params[:attachments][:description],
                                            account_id: ticket.account_id)
    end
    cloud_attachment = ticket.cloud_files.build(params[:cloud_file_attachments].slice(:url, :filename, :application_id)) if params[:cloud_file_attachments]
    resolution_note = params[:resolution_notes] || Faker::Lorem.words(number: 10).join
    agent_id = params[:responder_id] || @account.agents.first.user.id
    resolution = params.fetch(:resolution, true)
    ticket.build_resolution_notes(notes: resolution_note, notes_html: resolution_note, user_id: agent_id) if resolution
    current_workspace_id = Workspace.current.try(:display_id)
    ticket.workspace_id = (params[:workspace_id] && params[:workspace_id] != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) ? params[:workspace_id] : (current_workspace_id && current_workspace_id != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) ? current_workspace_id : Workspace.primary_workspace_display_id
    ticket.save_ticket
    attachment.save! if attachment
    cloud_attachment.save! if cloud_attachment
    ticket
  end

  def create_tickets_with_tag_uses(workspace_id: Workspace.primary_workspace_display_id, tag_name: nil, count: 3)
    tag_name = tag_name.presence || Faker::Lorem.words(number: 1).join
    tag = Helpdesk::Tag.find_or_create_by!(account_id: @account.id, name: tag_name)
    count.times do
      ticket = create_ticket
      FactoryBot.create(:tag_uses, tag_id: tag.id, taggable_type: 'Helpdesk::Ticket', taggable_id: ticket.id, workspace_id: workspace_id)
    end
  end

  def create_related_ticket(params = {}, return_parent = false)
    parent_ticket = create_ticket(params)
    child_ticket = create_ticket(params)
    association = parent_ticket.minor_tickets_association.build(minor_ticket_id: child_ticket.id)
    association.save!
    return (return_parent ? parent_ticket : child_ticket ).reload
  end

  def ticket_incremented? ticket_size
    @account.reload
    @account.tickets.size.should eql ticket_size+1
  end

  def create_test_time_entry(params = {}, test_ticket = nil)
    ticket = test_ticket.blank? ? create_ticket : test_ticket
    time_sheet = FactoryBot.build(:time_sheet, user_id: params[:agent_id] || @agent.id,
                                            workable_id: ticket.id,
                                            account_id: @account.id,
                                            billable: params[:billable] || 1,
                                            note: Faker::Lorem.sentence(word_count: 3),
                                            time_spent: params[:time_spent] || 0 )
    time_sheet.save
    time_sheet
  end

  def create_dropdown_field(options={})
    account = options[:account] || @account
    existing_entry = account.flexifield_def_entries.where("flexifield_name LIKE 'ffs_%'").order(:flexifield_name).last
    number = existing_entry ? existing_entry.flexifield_name.split("_")[1].to_i+1 : 1
    flexifield_name = "ffs_" + ((number < 10) ? "0#{number}" : number.to_s)
    field_alias = options[:field_alias] || "#{Faker::Name.name}_#{account.id}"
    flexifield_def_entry = FactoryBot.build(
                                              :flexifield_def_entry,
                                              flexifield_def_id: account.flexi_field_defs.find_by(name: "Ticket_#{account.id}").id,
                                              flexifield_alias: field_alias,
                                              flexifield_name: flexifield_name,
                                              flexifield_coltype: "dropdown",
                                              account_id: account.id
                                            )
    flexifield_def_entry.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    flexifield_def_entry.save
    custom_field = FactoryBot.build( :ticket_field, account_id: account.id,
      :name => field_alias, :field_type => "custom_dropdown", :required => true, :visible_in_portal => true,
      required_in_portal: true, required_for_closure: true, flexifield_def_entry_id: flexifield_def_entry.id)
    custom_field.label = options[:label] || field_alias
    custom_field.label_in_portal = options[:label_in_portal] || field_alias

    custom_field.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    custom_field.save
    choices = options[:choices] || ['test&amp;']
    picklist_vals_l1 = []
    choices.each_with_index do |l1_val, index1|
      picklist_vals_l1 << FactoryBot.build(:picklist_value, account_id: account.id,
                                                             pickable_type: 'Helpdesk::TicketField',
                                                             pickable_id: custom_field.id,
                                                             position: index1 + 1,
                                                             value: l1_val)
      picklist_vals_l1.last.save
    end
    Account.current.clear_ticket_fields_from_cache
    Account.current.clear_all_ticket_custom_fields
    Account.current.clear_workspaces_from_cache
    Account.current.remove_instance_variable("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
    Account.current.reload
    field_ws = custom_field.workspace.make_current
    create_ticket_field_mapping(@account.id, { workspace_id: field_ws.display_id })
    Workspace.current.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: field_ws.display_id)
    Workspace.current.clear_ticket_fields_from_cache
    custom_field.reload
  end

  def create_multiselect_dropdown_field(options = {})
    field_alias = options[:field_alias] || random_ticket_field_label(7)
    field_name = "#{Import::CustomField::PREFIX_KEY_FIELDS['custom_multi_select_dropdown']}#{field_alias}_#{@account.id}"
    field_choices = options[:choices] || [ { 'value' => 'India' }, { 'value' => 'Australia' }, { 'value' => 'England' }, { 'value' => 'New Zealand' } ]
    ms_count = Account.current.ticket_multi_select_fields_from_cache.count
    existing_entry = @account.flexifield_def_entries.where("flexifield_name LIKE 'ffs_%'").order(:flexifield_name).last
    number = existing_entry ? existing_entry.flexifield_name.split("_")[1].to_i + 1 : 1
    flexifield_name = "ffs_" + ((number < 10) ? "0#{number}" : number.to_s)
    flexifield_def_entry = FactoryBot.build(
                              :flexifield_def_entry,
                              flexifield_def_id: @account.flexi_field_defs.find_by(name: "Ticket_#{@account.id}").id,
                              flexifield_alias: field_name,
                              flexifield_name: flexifield_name,
                              flexifield_coltype: "dropdown",
                              account_id: @account.id
                            )
    flexifield_def_entry.save
    custom_field = FactoryBot.build( :ticket_field, account_id: @account.id,
      name: field_name, field_type: 'custom_multi_select_dropdown', required: false, visible_in_portal: true,
      prefered_ff_col: "#{MSF_VIR_COL_PREFIX[:ticket]}#{ms_count}", editable_in_portal: true, required_in_portal: false,
      flexifield_def_entry_id: flexifield_def_entry.id, picklist_values_attributes: field_choices)
    custom_field.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    custom_field.label = custom_field.label_in_portal = field_alias
    custom_field.save
    Account.current.clear_ticket_fields_from_cache
    Account.current.clear_ticket_multi_select_fields_from_cache
    Account.current.clear_all_ticket_custom_fields
    Account.current.clear_workspaces_from_cache
    Account.current.remove_instance_variable("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
    Account.current.reload
    field_ws = custom_field.workspace.make_current
    create_ticket_field_mapping(@account.id, { workspace_id: field_ws.display_id })
    Workspace.current.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: field_ws.display_id)
    Workspace.current.clear_ticket_fields_from_cache
    custom_field
  end

  def create_custom_content_field(options = {})
    field_alias = options[:field_alias] || random_ticket_field_label(7)
    content_field = FactoryBot.build( :ticket_field, account_id: @account.id,
                                      name: field_alias, field_type: 'custom_content', required: false, visible_in_portal: true,
                                      flexifield_def_entry_id: nil, editable_in_portal: true, required_in_portal: false,
                                      field_options: { content_details: "This is a content field #{field_alias}" })
    content_field.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    content_field.label = content_field.label_in_portal = field_alias
    content_field.save
    Account.current.clear_ticket_fields_from_cache
    Account.current.clear_all_ticket_custom_fields
    Account.current.clear_workspaces_from_cache
    Account.current.remove_instance_variable("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
    Account.current.reload
    field_ws = content_field.workspace.make_current
    create_ticket_field_mapping(@account.id, { workspace_id: field_ws.display_id })
    Workspace.current.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: field_ws.display_id)
    Workspace.current.clear_ticket_fields_from_cache
    content_field
  end

  def create_custom_nested_field(options = {})
    nested_field = create_nested_field_ticket(options)
    field_ws = nested_field.workspace.make_current
    create_ticket_field_mapping(@account.id, { workspace_id: field_ws.display_id })
    Workspace.current.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: field_ws.display_id)
    Workspace.current.clear_ticket_fields_from_cache
    nested_field
  end

  def create_multi_lookup_field(options = {})
    field_alias = options[:field_alias] || random_ticket_field_label(7)
    field_name = "#{Import::CustomField::PREFIX_KEY_FIELDS['custom_multi_select_dropdown']}#{field_alias}_#{@account.id}"
    ms_count = format('%02d', Import::CustomField::MS_FIELD_LIMIT - Account.current.memoized_ticket_multi_lookup_fields.count)
    existing_entry = @account.flexifield_def_entries.where("flexifield_name LIKE 'ffs_%'").order(:flexifield_name).last
    number = existing_entry ? existing_entry.flexifield_name.split("_")[1].to_i + 1 : 1
    flexifield_name = "ffs_" + ((number < 10) ? "0#{number}" : number.to_s)
    flexifield_def_entry = FactoryBot.build(
                              :flexifield_def_entry,
                              flexifield_def_id: @account.flexi_field_defs.find_by(name: "Ticket_#{@account.id}").id,
                              flexifield_alias: field_name,
                              flexifield_name: flexifield_name,
                              flexifield_coltype: "dropdown",
                              account_id: @account.id
                            )
    flexifield_def_entry.save
    custom_field = FactoryBot.build( :ticket_field, account_id: @account.id,
      name: field_name, field_type: 'custom_multi_lookup', required: false, visible_in_portal: true,
      prefered_ff_col: "#{MSF_VIR_COL_PREFIX[:ticket]}#{ms_count}", editable_in_portal: true, required_in_portal: false,
      flexifield_def_entry_id: flexifield_def_entry.id)
    custom_field.field_options = {}
    data_source = options[:data_source] || 4
    conditions = options[:condition] || []
    custom_field.field_options = { 'data_source' => (data_source.to_s.starts_with?('bo') ? data_source : LookupFields::Constants::DATA_SOURCES[data_source][0]).to_s, 'bo_id' => options[:bo_id], 'conditions' => conditions }
    custom_field.field_options.merge!({meta: options[:meta]}) if options[:meta]
    custom_field.label = custom_field.label_in_portal = options[:field_alias] if options[:field_alias]
    custom_field.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    max_pos = Account.current.ticket_fields.length + 1
    custom_field.build_field_mapping({position: max_pos})
    custom_field.save
    Account.current.clear_ticket_fields_from_cache
    Account.current.clear_ticket_multi_select_fields_from_cache
    Account.current.clear_all_ticket_custom_fields
    Account.current.clear_workspaces_from_cache
    Account.current.reload
    field_ws = custom_field.workspace.make_current
    create_ticket_field_mapping(@account.id, { workspace_id: field_ws.display_id })
    Workspace.current.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: field_ws.display_id)
    Workspace.current.clear_ticket_fields_from_cache
    custom_field
  end

  # field_type - text/paragraph
  def create_custom_text_field(field_type: 'text', old_limit: false, options: {})
    account = options[:account] || @account
    field_alias = options[:name] || random_ticket_field_label(7)
    custom_field_hash = {
                          account_id: account.id,
                          name: "#{field_alias.downcase}_#{account.id}",
                          label: field_alias,
                          label_in_portal: field_alias,
                          field_type: "custom_#{field_type}",
                          flexifield_def_entry_id: nil
                        }
    if old_limit
      ff_def_entries = account.flexifield_def_entries.where(flexifield_coltype: Import::CustomField::FIELD_COLUMN_MAPPING[field_type][0])
      used_columns = ff_def_entries.collect { |ff_entry| ff_entry.flexifield_name }
      available_columns = Import::CustomField::FIELD_COLUMN_MAPPING[field_type][1] - used_columns
      flexifield_def_entry = FactoryBot.build(:flexifield_def_entry, flexifield_def_id: account.flexi_field_defs.find_by(module: 'Ticket').id,
                                                                      flexifield_alias: "#{field_alias.downcase}_#{account.id}",
                                                                      flexifield_name: available_columns.first,
                                                                      flexifield_order: 5,
                                                                      flexifield_coltype: field_type,
                                                                      account_id: account.id
                                              )
      flexifield_def_entry.save
      custom_field_hash.merge!(flexifield_def_entry_id: flexifield_def_entry.id)
    else
      field_limit = Import::CustomField::NON_FLEXIFIELDS["custom_#{field_type}".to_sym]
      used_columns = Account.current.all_ticket_fields.reload.select { |x| x.safe_send("non_filterable_#{field_type}_field?") }.map(&:prefered_ff_col)
      available_columns = field_limit - used_columns
      custom_field_hash.merge!(prefered_ff_col: available_columns.first)
    end
    parent_custom_field = FactoryBot.build(:ticket_field, custom_field_hash)
    parent_custom_field.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    max_pos = Account.current.ticket_fields.length + 1
    parent_custom_field.build_field_mapping({ position: max_pos })
    parent_custom_field.save
    Account.current.clear_all_ticket_custom_fields
    Account.current.clear_ticket_fields_from_cache
    Account.current.clear_workspaces_from_cache
    Account.current.remove_instance_variable("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
    Account.current.reload
    field_ws = parent_custom_field.workspace.make_current
    create_ticket_field_mapping(@account.id, { workspace_id: field_ws.display_id })
    Workspace.current.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: field_ws.display_id)
    Workspace.current.clear_ticket_fields_from_cache
    parent_custom_field
  end

  def create_ticket_lookup_field(options = {})
    field_alias = options[:field_alias] || random_ticket_field_label(7)
    field_name = "#{Import::CustomField::PREFIX_KEY_FIELDS['custom_lookup']}#{field_alias}_#{@account.id}"
    lookup_count = format('%02d', Import::CustomField::NON_FLEXI_LIMITS[:custom_lookup] - Account.current.memoized_ticket_lookup_fields.count)
    custom_field = FactoryBot.build( :ticket_field, account_id: @account.id,
      name: field_name, field_type: 'custom_lookup', required: options[:required] || false, visible_in_portal: true,
      prefered_ff_col: options[:global_prefix].present? ? "#{options[:global_prefix]}#{lookup_count}" : "#{Import::CustomField::LF_VIR_COL_PREFIX}#{lookup_count}", editable_in_portal: true, required_in_portal: false,
      flexifield_def_entry_id: nil)
    custom_field.label = custom_field.label_in_portal = field_alias
    data_source = options[:data_source] || 4
    condition = options[:condition] || []
    custom_field.field_options = { 'data_source' => (data_source.to_s.starts_with?('bo_') ? data_source : LookupFields::Constants::DATA_SOURCES[data_source][0]).to_s, 'bo_id' => options[:bo_id], 'conditions' => condition}
    custom_field.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    max_pos = Account.current.ticket_fields.length + 1
    custom_field.build_field_mapping({position: max_pos})
    custom_field.save
    Account.current.clear_ticket_fields_from_cache
    Account.current.clear_workspaces_from_cache
    Account.current.remove_instance_variable("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
    Account.current.reload
    field_ws = custom_field.workspace.make_current
    create_ticket_field_mapping(@account.id, { workspace_id: field_ws.display_id })
    Workspace.current.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: field_ws.display_id)
    Workspace.current.clear_ticket_fields_from_cache
    custom_field
  end

  def create_asset_ticket_lookup_field(options = {})
    field_alias = options[:field_alias] || random_ticket_field_label(7)
    field_name = "#{Import::CustomField::PREFIX_KEY_FIELDS['custom_lookup']}#{field_alias}_#{@account.id}"
    lookup_count = format('%02d', Import::CustomField::NON_FLEXI_LIMITS[:custom_lookup] - Account.current.memoized_ticket_lookup_fields.count)
    custom_field = FactoryBot.build( :ticket_field, account_id: @account.id,
      name: field_name, field_type: 'custom_lookup', required: options[:required] || false, visible_in_portal: true,
      prefered_ff_col: options[:global_prefix].present? ? "#{options[:global_prefix]}#{lookup_count}" : "#{Import::CustomField::LF_VIR_COL_PREFIX}#{lookup_count}", editable_in_portal: true, required_in_portal: false,
      flexifield_def_entry_id: nil)
    custom_field.label = custom_field.label_in_portal = field_alias
    data_source = options[:data_source] || 4
    condition = options[:condition] || []
    custom_field.field_options = { 'data_source': data_source, 'bo_id' => options[:bo_id], 'conditions' => condition}
    custom_field.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    max_pos = Account.current.ticket_fields.length + 1
    custom_field.build_field_mapping({position: max_pos})
    custom_field.save
    Account.current.clear_ticket_fields_from_cache
    Account.current.clear_workspaces_from_cache
    Account.current.remove_instance_variable("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
    Account.current.reload
    field_ws = custom_field.workspace.make_current
    create_ticket_field_mapping(@account.id, { workspace_id: field_ws.display_id })
    Workspace.current.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: field_ws.display_id)
    Workspace.current.clear_ticket_fields_from_cache
    custom_field
  end

  def create_date_field(options = {})
    existing_entry = @account.flexifield_def_entries.where("flexifield_name LIKE 'ff_date_%'").order(:flexifield_name).last
    number = existing_entry ? existing_entry.flexifield_name.split("_")[1].to_i + 1 : 1
    flexifield_name = "ff_date_" + ((number < 10) ? "0#{number}" : number.to_s)
    field_alias = options[:field_alias] || "#{Faker::Name.name}_#{@account.id}"
    flexifield_def_entry = FactoryBot.build(
                                              :flexifield_def_entry,
                                              flexifield_def_id: @account.flexi_field_defs.find_by(name: "Ticket_#{@account.id}").id,
                                              flexifield_alias: field_alias,
                                              flexifield_name: flexifield_name,
                                              flexifield_coltype: "date",
                                              account_id: @account.id
                                            )
    flexifield_def_entry.save
    custom_field = FactoryBot.build( :ticket_field, account_id: @account.id,
      name: field_alias, field_type: "custom_date", required: true, visible_in_portal: true,
      required_in_portal: true, required_for_closure: true, flexifield_def_entry_id: flexifield_def_entry.id, field_options: { "date_only": false })
    custom_field.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    custom_field.save
    Account.current.clear_ticket_fields_from_cache
    Account.current.clear_workspaces_from_cache
    Account.current.remove_instance_variable("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
    Account.current.reload
    custom_field
  end

  def create_global_date_field(options = {})
    custom_field = FactoryBot.build( :ticket_field, account_id: @account.id,
      name: "#{Faker::Name.name}_#{@account.id}", field_type: "custom_date", required: true, visible_in_portal: true,
      required_in_portal: true, required_for_closure: true, flexifield_def_entry_id: nil)
    global_date_count = Account.current.all_ticket_fields_from_cache.select { |field| field.global_field? && field.field_type.eql?('custom_date') }
    global_date_col = format('%02d', Import::CustomField::GLOBAL_FIELD_LIMITS[:custom_date] - global_date_count.length)
    custom_field.prefered_ff_col = "gf_date_#{global_date_col}"
    custom_field.workspace_id = options[:workspace_id] || Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    custom_field.save
    Account.current.clear_ticket_fields_from_cache
    Account.current.clear_workspaces_from_cache
    Account.current.remove_instance_variable("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
    Account.current.reload
    custom_field
  end

  def create_global_date_only_field(options = {})
    custom_field = FactoryBot.build( :ticket_field, account_id: @account.id,
      name: "#{Faker::Name.name}_#{@account.id}", field_type: "custom_date", required: true, visible_in_portal: true,
      required_in_portal: true, required_for_closure: true, flexifield_def_entry_id: nil, field_options: {date_only: true})
    global_date_count = Account.current.all_ticket_fields_from_cache.select { |field| field.global_field? && field.field_type.eql?('custom_date') }
    global_date_col = format('%02d', Import::CustomField::GLOBAL_FIELD_LIMITS[:custom_date] - global_date_count.length)
    custom_field.prefered_ff_col = "gf_date_#{global_date_col}"
    custom_field.workspace_id = options[:workspace_id] || Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    custom_field.save
    Account.current.clear_ticket_fields_from_cache
    Account.current.clear_workspaces_from_cache
    Account.current.remove_instance_variable("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
    Account.current.reload
    custom_field
  end

  def create_global_number_field(options = {})
    custom_field = FactoryBot.build( :ticket_field, account_id: @account.id,
      name: "#{Faker::Name.name}_#{@account.id}", field_type: "custom_number", required: true, visible_in_portal: true,
      required_in_portal: true, required_for_closure: true, flexifield_def_entry_id: nil)
    global_count = Account.current.all_ticket_fields_from_cache.select { |field| field.global_field? && field.field_type.eql?('custom_number') }
    global_number_col = format('%02d', Import::CustomField::GLOBAL_FIELD_LIMITS[:custom_number] - global_count.length)
    custom_field.prefered_ff_col = "gf_int_#{global_number_col}"
    custom_field.workspace_id = options[:workspace_id] || Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    custom_field.save
    Account.current.clear_ticket_fields_from_cache
    Account.current.clear_workspaces_from_cache
    Account.current.remove_instance_variable("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
    Account.current.reload
    custom_field
  end

  def clear_all_ws_ticket_field_cache(account)
    account.workspaces.each do |workspace|
      clear_ws_ticket_field_cache(workspace)
    end
  end

  def clear_ws_ticket_field_cache(workspace)
    workspace.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Helpdesk::TicketField", workspace_id: workspace.display_id)
    workspace.clear_ticket_fields_from_cache
    workspace.clear_all_ticket_custom_fields
    workspace.all_ticket_fields_from_cache
    workspace.clear_ticket_sources_from_cache
  end

  def generate_tickets(count, params = {})
    count.times do
      create_ticket(params.merge!({ requester_id: User.current.id}))
    end
  end

  def ticket_output
    {
      ticket: {
        id: Faker::Number.digit,
        status: "Open",
        requester: Faker::Name.name,
        group: nil,
        agent: nil,
        priority: "Low",
        source: "Portal",
        urgency: "Low",
        impact: "Low",
        department: nil,
        due_by: Time.now + 10.days,
        created_at: Time.now,
        updated_at: Time.now,
        ticket_type: "Incident",
        subject: Faker::Lorem.sentence,
        description: Faker::Lorem.sentence,
        category: nil,
        sub_category: nil,
        item_category: nil,
        attachments: [],
        meta: {
          requester: "Requester",
          subject: "Subject",
          ticket_type: "Type",
          source: "Source",
          status: "Status",
          urgency: "Urgency",
          impact: "Impact",
          priority: "Priority",
          group: "Group",
          agent: "Assigned to",
          department: "Department",
          description: "Description",
          category: "Category",
          sub_category: "Sub-Category",
          item_category: "Item",
          due_by: "Due by"
        }
      }
    }
  end

  def notes_output
  {
    ticket_conversations: [
      {
        id: Faker::Number.digit,
        body: Faker::Lorem.sentence,
        body_html: Faker::Lorem.sentence,
        incoming: false,
        private: true,
        created_at: Time.now,
        updated_at: Time.now,
        cc_emails: [],
        from_email: Faker::Internet.email,
        to_emails: [
          Faker::Internet.email
        ],
        bcc_emails: [],
        user_name: Faker::Name.name,
        source: 'email',
        attachments: []
      }
    ]
  }
  end

  def ticket_custom_field_model_changes(field, value, deleted_ids = nil, nullified = false)
    model_changes = {
      id: field.id,
      name: field.label,
      value: value
    }
    model_changes[:deleted_ids] = deleted_ids if deleted_ids
    model_changes[:nullified] = true if nullified
    model_changes
  end

  def ticket_lookup_field_model_changes(field, data_source, value, deleted_ids = nil, old_value = nil, new_value = nil, nullified = false)
    model_changes = {
      id: field.id,
      datasource: data_source,
      name: field.label,
      value: value
    }
    model_changes[:value_hash] = [old_value, new_value] unless new_value.nil?
    model_changes[:nullified] = true if nullified
    model_changes[:deleted_ids] = deleted_ids if deleted_ids
    model_changes
  end

  def ticket_central_payload
    v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }.each { |x| x.deep_symbolize_keys! }
    v2_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'Helpdesk::Ticket' }.first[:args][0][:params]
    v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
    v2_obj.safe_send(:build_payload, v2_params)
  end

  def add_email_notifications
    Workspace.all.each do |workspace|
      next if workspace.global?

      workspace_id = workspace.display_id
      email_notifications = [
        {
          notification_type: EmailNotification::TICKET_SHARED_CC,
          account_id: @account.id,
          requester_notification: false,
          agent_notification: false,
          requester_template: '<p>Hi<br /><br />{{sharer_name}} has shared a ticket with you:<br />Ticket: {{ticket.id}} - {{ticket.subject}} <br />Description: {{ticket.description}}<br />Requester: {{ticket.requester.name}}<br /><br />To view the status of the ticket or add comments, please visit<br />{{ticket.public_url}}<br /><br />Sincerely,{{service_desk_name}} Support Team</p>',
          requester_subject_template: "Added to the ticket - [{{ticket.id}}] {{ticket.subject}}",
          workspace_id: workspace_id
        },
        { notification_type: EmailNotification::TICKET_RESOLVED_CC,
          account_id: @account.id,
          requester_notification: false,
          agent_notification: false,
          requester_template: '<p>Hi<br /><br /> The ticket shared with you has been resolved.<br />Ticket: {{ticket.id}} - {{ticket.subject}} <br />Description: {{ticket.description}}<br />Agent: {{ticket.agent.name}}<br /><br />To view the status of the ticket or add comments, please visit<br />{{ticket.public_url}}<br /><br />Sincerely,{{service_desk_name}} Support Team</p>',
          requester_subject_template: "Ticket Resolved - {{ticket.subject}}",
          workspace_id: workspace_id
        },
        { notification_type: EmailNotification::TICKET_CLOSED_CC,
          account_id: @account.id,
          requester_notification: false,
          agent_notification: false,
          requester_template: '<p>Hi<br /><br />The ticket shared with you has been closed.<br />Ticket: {{ticket.id}} - {{ticket.subject}} <br />Description: {{ticket.description}}<br />Requester: {{ticket.requester.name}}<br />Agent: {{ticket.agent.name}}<br /><br />To view the status of the ticket or add comments, please visit<br />{{ticket.public_url}}<br /><br />Sincerely,{{service_desk_name}} Support Team</p>',
          requester_subject_template: "Ticket Closed - {{ticket.subject}}",
          workspace_id: workspace_id
        },
        { notification_type: EmailNotification::REQUESTED_ITEM_STAGE_CHANGE_CC,
          account_id: @account.id,
          requester_notification: false,
          agent_notification: false,
          requester_template: '<p>Hi<br /><br />The following Items in the ticket shared with you has been {{stage}}:<br />Ticket: {{ticket.id}} - {{ticket.subject}}<br /><br />{{cancel_reason}}<br /><br />{{items_list}}<br /><br />To view the status of the ticket or add comments, please visit<br />{{ticket.public_url}}<br /><br />Sincerely,{{service_desk_name}} Support Team</p>',
          requester_subject_template: "Item {{stage}} - {{ticket.subject}}",
          workspace_id: workspace_id
        },
        { notification_type: EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED_CC,
          account_id: @account.id,
          requester_notification: false,
          agent_notification: false,
          requester_template: '<p>Hi<br /><br />The service request shared with you has been {{service_request_approval}} by {{approval.last_approver_name}}<br />Ticket: {{ticket.id}} - {{ticket.subject}} <br />Description: {{ticket.description}}<br />Requester: {{ticket.requester.name}}<br /><br />To view the status of the ticket or add comments, please visit<br />{{ticket.public_url}}<br /><br />Sincerely,{{service_desk_name}}</p>',
          requester_subject_template: "Service Request Approved/Rejected - [{{ticket.id}}] {{ticket.subject}}",
          workspace_id: workspace_id
        }
      ]

      Itil::EmailNotification.seed_many(:account_id, :notification_type, :workspace_id, email_notifications )
    end
  end

  class Response
      attr_accessor :body, :status, :response_headers

      def initialize(body)
        @body = body
        @status = 200
        @response_headers = {}
      end
  end

  def build_ticket_with_custom_fields(params = {})
    {
      helpdesk_ticket: build_helpdesk_ticket_attributes(params),
      id: params[:id]
    }
  end

  def build_helpdesk_ticket_attributes(params)
    {
      email:              default_value(params, :email, Faker::Internet.email),
      requester_id:       default_value(params, :requester_id, ""),
      subject:            default_value(params, :subject, "Default Subject"),
      ticket_type:        default_value(params, :ticket_type, "Incident"),
      source:             default_value(params, :source, TicketConstants::SOURCE_NAMES_BY_KEY.key('phone')),
      status:             default_value(params, :status, ::Ticket::TicketField::TicketStatus::OPEN),
      urgency:            default_value(params, :urgency, TicketConstants::URGENCY_NAMES_BY_KEY.key('low')),
      impact:             default_value(params, :impact, TicketConstants::IMPACT_NAMES_BY_KEY.key('low')),
      priority:           default_value(params, :priority, TicketConstants::PRIORITY_NAMES_BY_KEY.key('low')),
      group_id:           default_value(params, :group_id, ""),
      responder_id:       default_value(params, :responder_id, ""),
      ticket_body_attributes: default_value(params, :ticket_body_attributes, { "description_html" => "<p>Testing</p>" }),
      department_id:      default_value(params, :department_id, Account.current.departments.first.id),
      custom_field:       default_value(params, :custom_field, {}),
      workspace_id:       default_value(params, :workspace_id, Account.current.workspaces.current.display_id)
    }
  end

  def default_value(params, key, default)
    params.key?(key) ? params[key] : default
  end

  def ticket_attributes(subject, account, client, department)
    {
      subject: subject,
      email: "user@example.com",
      requester_id: user.id,
      ticket_type: "Incident",
      urgency: TicketConstants::URGENCY_NAMES_BY_KEY.keys.sample,
      impact: TicketConstants::IMPACT_NAMES_BY_KEY.keys.sample,
      priority: TicketConstants::PRIORITY_NAMES_BY_KEY.key("low"),
      department_id: department.id,
      custom_field: { "custom_text1_#{account.id}" => "custom_text1" },
      workspace_id: client.display_id
    }
  end
end
