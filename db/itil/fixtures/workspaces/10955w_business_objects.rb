include Itil::BusinessObject::BoConstants
extend Itil::BusinessObject::LegoUtil

def self.account
  Account.current
end

def self.workspace
  Workspace.current
end

def self.workspace_id
  Current.workspace_creation_seeding[:workspace_id]
end

def self.workspace_name
  Current.workspace_creation_seeding[:workspace_name]
end

def self.common_ws_name_id
  "#{workspace_name} #{workspace_id}"
end

def self.common_groups_with_ws_name(group_mapper,team_name)
  group_mapper[team_name] || group_mapper["#{common_ws_name_id} - #{team_name}"]
end

def self.system_user_id
  account.system_user_from_cache.id
end

def self.create_bo_entity_fixture(lego_entity)
  begin
    bo_title = 'Service Item Approvals'
    bo_description = 'This is a sample object to store additional information about the Items available on the Service Catalog such as designated Approvers, Vendor Information and Category. When a request for an item in this list is raised, you can use this information within the workflows to enrich your automations. Check out our sample workflow “Service Item Approvals/Routing with Custom Objects”'
    Itil::BusinessObject.seed(:account_id, :title, :workspace_id) do |s|
      s.account_id = account.id
      s.lego_entity_id = lego_entity.id
      s.title = bo_title
      s.description = bo_description
      s.last_updated_user_id = system_user_id
      s.workspace_id = workspace_id
    end
    Account.current.business_objects.find_by(lego_entity_id: lego_entity.id).safe_send(:populate_lego_field_api_names)
  rescue => e
    Rails.logger.info("e.message: #{e.message}")
    Rails.logger.info("e.backtrace: #{e.backtrace}")
  end
end

def self.hr_entity_records(lego_entity)
  catalog_item_names = ["Financial Assistance", "Domestic Relocation Assistance"]
  catalog_item_mapper = workspace.catalog_items.where(name: catalog_item_names).pluck(:name, :id).to_h

  group_names = ["Benefits and Compensation Team", "#{common_ws_name_id} - Benefits and Compensation Team"]
  group_mapper = workspace.groups.where(name: group_names).pluck(:name, :id).to_h

  catalog_item_values = ['Employee Benefits']
  category_picklist_mapper = account.category_picklist_values.where(value: catalog_item_values).pluck(:value, :display_id).to_h

  user_emails = ['jack@freshservice.com', 'andrea@freshservice.com']
  user_name_mapper = account.all_users.where(email: user_emails).pluck(:email, :id).to_h

  [{
     item_name: bo_lookup_flag? ? catalog_item_mapper['Financial Assistance'] : catalog_item_mapper['Financial Assistance'].to_s,
     approver: bo_lookup_flag? ? user_name_mapper['jack@freshservice.com'] : user_name_mapper['jack@freshservice.com'].to_s,
     agent_group: bo_lookup_flag? ? common_groups_with_ws_name(group_mapper, 'Benefits and Compensation Team') : common_groups_with_ws_name(group_mapper, 'Benefits and Compensation Team').to_s,
     category_dd1: category_picklist_mapper['Employee Benefits'].to_s,
     bo_created_by: "#{system_user_id}",
     bo_updated_by: "#{system_user_id}",
     bo_created_at: time_now,
     bo_updated_at: time_now,
     bo_display_id: increment_record_display_id(lego_entity.id)
   },
   {
     item_name: bo_lookup_flag? ? catalog_item_mapper['Domestic Relocation Assistance'] : catalog_item_mapper['Domestic Relocation Assistance'].to_s,
     approver: bo_lookup_flag? ? user_name_mapper['andrea@freshservice.com'] : user_name_mapper['andrea@freshservice.com'].to_s,
     agent_group: bo_lookup_flag? ? common_groups_with_ws_name(group_mapper, 'Benefits and Compensation Team') : common_groups_with_ws_name(group_mapper, 'Benefits and Compensation Team').to_s,
     category_dd1: category_picklist_mapper['Employee Benefits'].to_s,
     bo_created_by: "#{system_user_id}",
     bo_updated_by: "#{system_user_id}",
     bo_created_at: time_now,
     bo_updated_at: time_now,
     bo_display_id: increment_record_display_id(lego_entity.id)
   }
  ]
end

def self.add_bo_records_fixture(lego_entity)
  self.send("#{Current.workspace_creation_seeding[:template_type]}_entity_records", lego_entity).each do |record_json|
    lego_record = Lego::LegoRecord.new({ entity_id: lego_entity.id, data: record_json })
    lego_record.save
  end
end

def self.seed_hr_workspace_data_lego(lego_entity)
  begin
    unless Rails.env.test?
      create_bo_entity_fixture(lego_entity)
      add_bo_records_fixture(lego_entity)
    end
  rescue => e
    Rails.logger.tagged("ESM-FIXTURE") { Rails.logger.info("rescue in business_object data seeding Exception: #{e&.class} Exception Message: #{e&.message}- backtrace- #{e&.backtrace}, acc: #{Account.current.id}") }
    NewRelic::Agent.notice_error(e, {description: "Error occurred while creating business object for HR ws ACC ID = #{account.id}"}) if Rails.env.staging?
  end
end

def self.it_entity_records(lego_entity)
  catalog_item_names = ["Windows Laptop", "Apple MacBook", "Adobe Illustrator CC", "Adobe Photoshop CS6"]
  catalog_item_mapper = workspace.catalog_items.where(name: catalog_item_names).pluck(:name, :id).to_h

  group_names = ["Hardware Team", "Service Request Fulfillment Team", "#{common_ws_name_id} - Hardware Team", "#{common_ws_name_id} - Service Request Fulfillment Team"]
  group_mapper = workspace.groups.where(name: group_names).pluck(:name, :id).to_h

  catalog_item_values = ['Hardware', 'Software']
  category_picklist_mapper = account.category_picklist_values.where(value: catalog_item_values).pluck(:value, :display_id).to_h

  user_emails = ['jack@freshservice.com', 'andrea@freshservice.com']
  user_name_mapper = account.all_users.where(email: user_emails).pluck(:email, :id).to_h

  [
    {
      item_name: bo_lookup_flag? ? catalog_item_mapper['Windows Laptop'] : catalog_item_mapper['Windows Laptop'].to_s,
      approver: bo_lookup_flag? ? user_name_mapper['andrea@freshservice.com'] : user_name_mapper['andrea@freshservice.com'].to_s,
      vendor_information: 'Microsoft - sales@microsoft.com',
      agent_group: bo_lookup_flag? ? common_groups_with_ws_name(group_mapper, 'Hardware Team') : common_groups_with_ws_name(group_mapper, 'Hardware Team').to_s,
      category_dd1: category_picklist_mapper['Hardware'].to_s,
      bo_created_by: "#{system_user_id}",
      bo_updated_by: "#{system_user_id}",
      bo_created_at: time_now,
      bo_updated_at: time_now,
      bo_display_id: increment_record_display_id(lego_entity.id)
    },
    {
      item_name: bo_lookup_flag? ? catalog_item_mapper['Apple MacBook'] : catalog_item_mapper['Apple MacBook'].to_s,
      approver: bo_lookup_flag? ? user_name_mapper['andrea@freshservice.com'] : user_name_mapper['andrea@freshservice.com'].to_s,
      vendor_information: 'Apple-sales@apple.com',
      agent_group: bo_lookup_flag? ? common_groups_with_ws_name(group_mapper, 'Hardware Team') : common_groups_with_ws_name(group_mapper, 'Hardware Team').to_s,
      category_dd1: category_picklist_mapper['Hardware'].to_s,
      bo_created_by: "#{system_user_id}",
      bo_updated_by: "#{system_user_id}",
      bo_created_at: time_now,
      bo_updated_at: time_now,
      bo_display_id: increment_record_display_id(lego_entity.id)
    },
    {
      item_name: bo_lookup_flag? ? catalog_item_mapper['Adobe Illustrator CC'] : catalog_item_mapper['Adobe Illustrator CC'].to_s,
      approver: bo_lookup_flag? ? user_name_mapper['jack@freshservice.com'] : user_name_mapper['jack@freshservice.com'].to_s,
      vendor_information: 'Adobe- sales@adobe.com',
      agent_group: bo_lookup_flag? ? common_groups_with_ws_name(group_mapper, 'Service Request Fulfillment Team') : common_groups_with_ws_name(group_mapper, 'Service Request Fulfillment Team').to_s,
      category_dd1: category_picklist_mapper['Software'].to_s,
      bo_created_by: "#{system_user_id}",
      bo_updated_by: "#{system_user_id}",
      bo_created_at: time_now,
      bo_updated_at: time_now,
      bo_display_id: increment_record_display_id(lego_entity.id)
    },
    {
      item_name: bo_lookup_flag? ? catalog_item_mapper['Adobe Photoshop CS6'] : catalog_item_mapper['Adobe Photoshop CS6'].to_s,
      approver: bo_lookup_flag? ? user_name_mapper['jack@freshservice.com'] : user_name_mapper['jack@freshservice.com'].to_s,
      vendor_information: 'Adobe- sales@adobe.com',
      agent_group: bo_lookup_flag? ? common_groups_with_ws_name(group_mapper, 'Service Request Fulfillment Team') : common_groups_with_ws_name(group_mapper, 'Service Request Fulfillment Team').to_s,
      category_dd1: category_picklist_mapper['Software'].to_s,
      bo_created_by: "#{system_user_id}",
      bo_updated_by: "#{system_user_id}",
      bo_created_at: time_now,
      bo_updated_at: time_now,
      bo_display_id: increment_record_display_id(lego_entity.id)
    }
  ]
end

def self.seed_it_workspace_data_lego(lego_entity)
  begin
    unless Rails.env.test?
      create_bo_entity_fixture(lego_entity)
      add_bo_records_fixture(lego_entity)
    end
  rescue => e
    Rails.logger.tagged("ESM-FIXTURE") { Rails.logger.info("rescue in business_object data seeding Exception: #{e&.class} Exception Message: #{e&.message}- backtrace- #{e&.backtrace}") }
    NewRelic::Agent.notice_error(e, {description: "Error occurred while creating business object for it ws Acc ID = #{account.id}"}) if Rails.env.staging?
  end
end

def self.facilities_entity_records(lego_entity)
  catalog_item_names = ["Book Accommodation", "Book Flight Tickets", "Car Rental", "Weekend Office Access"]
  catalog_item_mapper = workspace.catalog_items.where(name: catalog_item_names).pluck(:name, :id).to_h

  group_names = ["Travel Desk Team", "Workplace Security Team", "#{common_ws_name_id} - Travel Desk Team", "#{common_ws_name_id} - Workplace Security Team"]
  group_mapper = workspace.groups.where(name: group_names).pluck(:name, :id).to_h

  catalog_item_values = ['Travel', 'Workplace Access and Security']
  category_picklist_mapper = account.category_picklist_values.where(value: catalog_item_values).pluck(:value, :display_id).to_h

  user_emails = ['jack@freshservice.com', 'andrea@freshservice.com']
  user_name_mapper = account.all_users.where(email: user_emails).pluck(:email, :id).to_h

  [{
     item_name: bo_lookup_flag? ? catalog_item_mapper['Book Accommodation'] : catalog_item_mapper['Book Accommodation'].to_s,
     approver: bo_lookup_flag? ? user_name_mapper['jack@freshservice.com'] : user_name_mapper['jack@freshservice.com'].to_s,
     agent_group: bo_lookup_flag? ? common_groups_with_ws_name(group_mapper, 'Travel Desk Team') : common_groups_with_ws_name(group_mapper, 'Travel Desk Team').to_s,
     category_dd1: category_picklist_mapper['Travel'].to_s,
     bo_created_by: "#{system_user_id}",
     bo_updated_by: "#{system_user_id}",
     bo_created_at: time_now,
     bo_updated_at: time_now,
     bo_display_id: increment_record_display_id(lego_entity.id)
   },
   {
     item_name: bo_lookup_flag? ? catalog_item_mapper['Book Flight Tickets'] : catalog_item_mapper['Book Flight Tickets'].to_s,
     approver: bo_lookup_flag? ? user_name_mapper['jack@freshservice.com'] : user_name_mapper['jack@freshservice.com'].to_s,
     agent_group: bo_lookup_flag? ? common_groups_with_ws_name(group_mapper, 'Travel Desk Team') : common_groups_with_ws_name(group_mapper, 'Travel Desk Team').to_s,
     category_dd1: category_picklist_mapper['Travel'].to_s,
     bo_created_by: "#{system_user_id}",
     bo_updated_by: "#{system_user_id}",
     bo_created_at: time_now,
     bo_updated_at: time_now,
     bo_display_id: increment_record_display_id(lego_entity.id)
   },
   {
     item_name: bo_lookup_flag? ? catalog_item_mapper['Car Rental'] : catalog_item_mapper['Car Rental'].to_s,
     approver: bo_lookup_flag? ? user_name_mapper['jack@freshservice.com'] : user_name_mapper['jack@freshservice.com'].to_s,
     agent_group: bo_lookup_flag? ? common_groups_with_ws_name(group_mapper, 'Travel Desk Team') : common_groups_with_ws_name(group_mapper, 'Travel Desk Team').to_s,
     category_dd1: category_picklist_mapper['Travel'].to_s,
     bo_created_by: "#{system_user_id}",
     bo_updated_by: "#{system_user_id}",
     bo_created_at: time_now,
     bo_updated_at: time_now,
     bo_display_id: increment_record_display_id(lego_entity.id)
   },
   {
     item_name: bo_lookup_flag? ? catalog_item_mapper['Weekend Office Access'] : catalog_item_mapper['Weekend Office Access'].to_s,
     approver: bo_lookup_flag? ? user_name_mapper['andrea@freshservice.com'] : user_name_mapper['andrea@freshservice.com'].to_s,
     agent_group: bo_lookup_flag? ? common_groups_with_ws_name(group_mapper, 'Workplace Security Team') : common_groups_with_ws_name(group_mapper, 'Workplace Security Team').to_s,
     category_dd1: category_picklist_mapper['Workplace Access and Security'].to_s,
     bo_created_by: "#{system_user_id}",
     bo_updated_by: "#{system_user_id}",
     bo_created_at: time_now,
     bo_updated_at: time_now,
     bo_display_id: increment_record_display_id(lego_entity.id)
   }
  ]
end

def self.seed_facilities_workspace_data_lego(lego_entity)
  begin
    unless Rails.env.test?
      create_bo_entity_fixture(lego_entity)
      add_bo_records_fixture(lego_entity)
    end
  rescue => e
    Rails.logger.tagged("ESM-FIXTURE") { Rails.logger.info("rescue in business_object data seeding Exception: #{e&.class} Exception Message: #{e&.message}- backtrace- #{e&.backtrace}") }
    NewRelic::Agent.notice_error(e, {description: "Error occurred while creating business object for facilities ws Acc ID = #{account.id}"}) if Rails.env.staging?
  end
end

def self.legal_entity_records(lego_entity)
  catalog_item_names = ["Non-Disclosure Agreement Review (Vendor)", "Non-Disclosure Agreement Review (Customer)"]
  catalog_item_mapper = workspace.catalog_items.where(name: catalog_item_names).pluck(:name, :id).to_h

  group_names = ["Customer Legal Documents Review Team", "Vendor Legal Documents Review Team", "#{common_ws_name_id} - Customer Legal Documents Review Team", "#{common_ws_name_id} - Vendor Legal Documents Review Team"]
  group_mapper = workspace.groups.where(name: group_names).pluck(:name, :id).to_h

  catalog_item_values = ['Legal Review - Vendor Documents', 'Legal Review - Customer Documents']
  category_picklist_mapper = account.category_picklist_values.where(value: catalog_item_values).pluck(:value, :display_id).to_h

  user_emails = ['jack@freshservice.com', 'andrea@freshservice.com']
  user_name_mapper = account.all_users.where(email: user_emails).pluck(:email, :id).to_h

  [{
     item_name: bo_lookup_flag? ? catalog_item_mapper['Non-Disclosure Agreement Review (Vendor)'] : catalog_item_mapper['Non-Disclosure Agreement Review (Vendor)'].to_s,
     approver: bo_lookup_flag? ? user_name_mapper['jack@freshservice.com'] : user_name_mapper['jack@freshservice.com'].to_s,
     agent_group: bo_lookup_flag? ? common_groups_with_ws_name(group_mapper, 'Vendor Legal Documents Review Team') : common_groups_with_ws_name(group_mapper, 'Vendor Legal Documents Review Team').to_s,
     category_dd1: category_picklist_mapper['Legal Review - Vendor Documents'].to_s,
     bo_created_by: "#{system_user_id}",
     bo_updated_by: "#{system_user_id}",
     bo_created_at: time_now,
     bo_updated_at: time_now,
     bo_display_id: increment_record_display_id(lego_entity.id)
   },
   {
     item_name: bo_lookup_flag? ? catalog_item_mapper['Non-Disclosure Agreement Review (Customer)'] : catalog_item_mapper['Non-Disclosure Agreement Review (Customer)'].to_s,
     approver: bo_lookup_flag? ? user_name_mapper['andrea@freshservice.com'] : user_name_mapper['andrea@freshservice.com'].to_s,
     agent_group: bo_lookup_flag? ? common_groups_with_ws_name(group_mapper, 'Customer Legal Documents Review Team') : common_groups_with_ws_name(group_mapper, 'Customer Legal Documents Review Team').to_s,
     category_dd1: category_picklist_mapper['Legal Review - Customer Documents'].to_s,
     bo_created_by: "#{system_user_id}",
     bo_updated_by: "#{system_user_id}",
     bo_created_at: time_now,
     bo_updated_at: time_now,
     bo_display_id: increment_record_display_id(lego_entity.id)
   }
  ]
end

def self.seed_legal_workspace_data_lego(lego_entity)
  begin
    unless Rails.env.test?
      create_bo_entity_fixture(lego_entity)
      add_bo_records_fixture(lego_entity)
    end
  rescue => e
    Rails.logger.tagged("ESM-FIXTURE") { Rails.logger.info("rescue in business_object data seeding Exception: #{e&.class} Exception Message: #{e&.message}- backtrace- #{e&.backtrace}") }
    NewRelic::Agent.notice_error(e, {description: "Error occurred while creating business object for legal ws Acc ID = #{account.id}"}) if Rails.env.staging?
  end
end

def self.finance_entity_records(lego_entity)
  catalog_item_names = ["Corporate Credit Card", "Advance Cash Request", "Advance Payroll Request"]
  catalog_item_mapper = workspace.catalog_items.where(name: catalog_item_names).pluck(:name, :id).to_h

  group_names = ["Accounts Payable Team", "Payroll Team", "#{common_ws_name_id} - Accounts Payable Team", "#{common_ws_name_id} - Payroll Team"]
  group_mapper = workspace.groups.where(name: group_names).pluck(:name, :id).to_h

  catalog_item_values = ['Reimbursements and Advances', 'Payroll']
  category_picklist_mapper = account.category_picklist_values.where(value: catalog_item_values).pluck(:value, :display_id).to_h

  user_emails = ['jack@freshservice.com', 'andrea@freshservice.com']
  user_name_mapper = account.all_users.where(email: user_emails).pluck(:email, :id).to_h

  [{
     item_name: bo_lookup_flag? ? catalog_item_mapper['Corporate Credit Card'] : catalog_item_mapper['Corporate Credit Card'].to_s,
     approver: bo_lookup_flag? ? user_name_mapper['jack@freshservice.com'] : user_name_mapper['jack@freshservice.com'].to_s,
     agent_group: bo_lookup_flag? ? common_groups_with_ws_name(group_mapper, 'Accounts Payable Team') : common_groups_with_ws_name(group_mapper, 'Accounts Payable Team').to_s,
     category_dd1: category_picklist_mapper['Reimbursements and Advances'].to_s,
     bo_created_by: "#{system_user_id}",
     bo_updated_by: "#{system_user_id}",
     bo_created_at: time_now,
     bo_updated_at: time_now,
     bo_display_id: increment_record_display_id(lego_entity.id)
   },
   {
     item_name: bo_lookup_flag? ? catalog_item_mapper['Advance Cash Request'] : catalog_item_mapper['Advance Cash Request'].to_s,
     approver: bo_lookup_flag? ? user_name_mapper['jack@freshservice.com'] : user_name_mapper['jack@freshservice.com'].to_s,
     agent_group: bo_lookup_flag? ? common_groups_with_ws_name(group_mapper, 'Accounts Payable Team') : common_groups_with_ws_name(group_mapper, 'Accounts Payable Team').to_s,
     category_dd1: category_picklist_mapper['Reimbursements and Advances'].to_s,
     bo_created_by: "#{system_user_id}",
     bo_updated_by: "#{system_user_id}",
     bo_created_at: time_now,
     bo_updated_at: time_now,
     bo_display_id: increment_record_display_id(lego_entity.id)
   },
   {
     item_name: bo_lookup_flag? ? catalog_item_mapper['Advance Payroll Request'] : catalog_item_mapper['Advance Payroll Request'].to_s,
     approver: bo_lookup_flag? ? user_name_mapper['andrea@freshservice.com'] : user_name_mapper['andrea@freshservice.com'].to_s,
     agent_group: bo_lookup_flag? ? common_groups_with_ws_name(group_mapper, 'Payroll Team') : common_groups_with_ws_name(group_mapper, 'Payroll Team').to_s,
     category_dd1: category_picklist_mapper['Payroll'].to_s,
     bo_created_by: "#{system_user_id}",
     bo_updated_by: "#{system_user_id}",
     bo_created_at: time_now,
     bo_updated_at: time_now,
     bo_display_id: increment_record_display_id(lego_entity.id)
   }
  ]
end

def self.seed_finance_workspace_data_lego(lego_entity)
  begin
    unless Rails.env.test?
      create_bo_entity_fixture(lego_entity)
      add_bo_records_fixture(lego_entity)
    end
  rescue => e
    Rails.logger.tagged("ESM-FIXTURE") { Rails.logger.info("rescue in business_object data seeding Exception: #{e&.class} Exception Message: #{e&.message}- backtrace- #{e&.backtrace}") }
    NewRelic::Agent.notice_error(e, {description: "Error occurred while creating business object for finance ws Acc ID = #{account.id}"}) if Rails.env.staging?
  end
end

def self.all_purpose_entity_records(lego_entity)
  catalog_item_names = ["Windows Laptop Request", "Purchase New Office Desktop"]
  catalog_item_mapper = workspace.catalog_items.where(name: catalog_item_names).pluck(:name, :id).to_h

  group_names = ["Equipment Management Team", "#{common_ws_name_id} - Equipment Management Team"]
  group_mapper = workspace.groups.where(name: group_names).pluck(:name, :id).to_h

  catalog_item_values = ['Office Equipment']
  category_picklist_mapper = account.category_picklist_values.where(value: catalog_item_values).pluck(:value, :display_id).to_h

  user_emails = ['jack@freshservice.com', 'andrea@freshservice.com']
  user_name_mapper = account.all_users.where(email: user_emails).pluck(:email, :id).to_h

  [{
     item_name: bo_lookup_flag? ? catalog_item_mapper['Windows Laptop Request'] : catalog_item_mapper['Windows Laptop Request'].to_s,
     approver: bo_lookup_flag? ? user_name_mapper['jack@freshservice.com'] : user_name_mapper['jack@freshservice.com'].to_s,
     agent_group: bo_lookup_flag? ? common_groups_with_ws_name(group_mapper, 'Equipment Management Team') : common_groups_with_ws_name(group_mapper, 'Equipment Management Team').to_s,
     category_dd1: category_picklist_mapper['Office Equipment'].to_s,
     bo_created_by: "#{system_user_id}",
     bo_updated_by: "#{system_user_id}",
     bo_created_at: time_now,
     bo_updated_at: time_now,
     bo_display_id: increment_record_display_id(lego_entity.id)
   },
   {
    item_name: bo_lookup_flag? ? catalog_item_mapper['Purchase New Office Desktop'] : catalog_item_mapper['Purchase New Office Desktop'].to_s,
    approver: bo_lookup_flag? ? user_name_mapper['andrea@freshservice.com'] : user_name_mapper['andrea@freshservice.com'].to_s,
    agent_group: bo_lookup_flag? ? common_groups_with_ws_name(group_mapper, 'Equipment Management Team') : common_groups_with_ws_name(group_mapper, 'Equipment Management Team').to_s,
    category_dd1: category_picklist_mapper['Office Equipment'].to_s,
    bo_created_by: "#{system_user_id}",
    bo_updated_by: "#{system_user_id}",
    bo_created_at: time_now,
    bo_updated_at: time_now,
    bo_display_id: increment_record_display_id(lego_entity.id)
  },
  ]
end

def self.seed_all_purpose_workspace_data_lego(lego_entity)
  begin
    unless Rails.env.test?
      create_bo_entity_fixture(lego_entity)
      add_bo_records_fixture(lego_entity)
    end
  rescue => e
    Rails.logger.tagged("ESM-FIXTURE") { Rails.logger.info("rescue in business_object data seeding Exception: #{e&.class} Exception Message: #{e&.message}- backtrace- #{e&.backtrace}") }
    NewRelic::Agent.notice_error(e, {description: "Error occurred while creating business object for all_purpose ws Acc ID = #{account.id}"}) if Rails.env.staging?
  end
end

def self.check_if_requester_present_else_create(user_email, first_name)
  user_emails = ['jack@freshservice.com', 'andrea@freshservice.com']
  user_name_mapper = account.all_users.where(email: user_emails).pluck(:email, :id).to_h
  user = user_name_mapper[user_email] || account.all_users.find_by(email: user_email)
  unless user
    user = account.users.build({email: user_email, first_name: first_name})
    user.skip_freshid = true if account.aloha_signup?
    user.save
  end
end

def self.update_lookup_fields(entity_fields)
  entity_fields.each do |field|
    next unless field[:type].eql?(FIELD_TYPES[:auto_complete]) && field[:field_options][:field_type].eql?(FIELD_OPTIONS_FIELD_TYPE[:auto_complete])
    field[:type] = FIELD_TYPES[:relationship]
    field[:related_entity_id] = LOOKUP_LEGO_ID_BY_ID[field[:field_options][:source_id]]
    field[:relationship_name] = field[:name]
    field[:child_relationship_name] = 'inv_' + field[:name]
    field[:field_options][:lego_related_object_type] = 'NATIVE'
  end
end

def self.bo_lookup_flag?
  Account.current.co_lookup_field_type?
end

unless workspace.try(:cloned_workspace?)
begin

  check_if_requester_present_else_create('andrea@freshservice.com', 'Andrea')
  check_if_requester_present_else_create('jack@freshservice.com', 'Jack')

  entity_fields = [{
    label: 'Item Name', name: 'item_name', required: true, type: FIELD_TYPES[:auto_complete], filterable: true, visible: true,
    field_options: { field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete], source_id: LOOKUP_ID_BY_NAME[:service_item] }
  },
  {
    label: 'Approver', name: 'approver', required: false, type: FIELD_TYPES[:auto_complete], filterable: true, visible: true,
    field_options: { field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete], source_id: LOOKUP_ID_BY_NAME[:requester] }
  },
  {
    label: 'Category', name: 'category', required: false, type: FIELD_TYPES[:section], filterable: false, visible: true,
    field_options: { field_type: FIELD_OPTIONS_FIELD_TYPE[:category_dep_dd],
                     source_id: DD_SOURCE_ID_BY_NAME[:ticket], field_id: workspace.ticket_fields.category_field&.id },
    fields: [
      { name: 'category_dd1', label: 'category_dd1', type: FIELD_TYPES[:auto_complete],
        filterable: true, visible: true, editable: true, deleted: false, required: false },
      { name: 'category_dd2', label: 'category_dd2', type: FIELD_TYPES[:auto_complete],
        filterable: true, visible: true, editable: true, deleted: false, required: false},
      { name: 'category_dd3', label: 'category_dd3', type: FIELD_TYPES[:auto_complete],
        filterable: true, visible: true, editable: true, deleted: false, required: false
      }]
  },
    {
      label: 'Agent Group', name: 'agent_group', required: false, type: FIELD_TYPES[:auto_complete], filterable: true, visible: true,
      field_options: { field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete], source_id: LOOKUP_ID_BY_NAME[:group] }
    }
  ]
  update_lookup_fields(entity_fields) if Account.current.co_lookup_field_type?
  bo_title = 'Service Item Approvals'
  bo_description = 'This is a sample object to store additional information about the Items available on the Service Catalog such as designated Approvers, Vendor Information and Category. When a request for an item in this list is raised, you can use this information within the workflows to enrich your automations.'
  entity_params = {
    title: bo_title,
    description: bo_description,
    fields: META_FIELDS + entity_fields
  }
  bo = Itil::BusinessObject.new({title: bo_title, workspace_id: workspace_id})
  lego_entity = create_lego_entity(entity_params, false, bo_api_name: set_and_fetch_api_name(bo))
  self.send("seed_#{Current.workspace_creation_seeding[:template_type]}_workspace_data_lego", lego_entity)
rescue => e
  Rails.logger.tagged("ESM-FIXTURE") { Rails.logger.info("rescue in business_object data seeding for workspace Exception: #{e&.class} Exception Message: #{e&.message}- backtrace- #{e&.backtrace}, acc: #{Account.current.id}") }
  NewRelic::Agent.notice_error(e, {description: "Error occurred while creating business object for Acc ID = #{account.id}"}) if Rails.env.staging?
end
end
