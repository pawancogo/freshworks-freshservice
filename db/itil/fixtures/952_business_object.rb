include Itil::BusinessObject::BoConstants
extend Itil::BusinessObject::LegoUtil

@account = Account.current
  def self.create_bo_entity_fixture
    entity_fields = [{
                         label: 'Item Name', name: 'item_name', required: true, type: FIELD_TYPES[:auto_complete], filterable: true, visible: true,
                         field_options: { field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete], source_id: LOOKUP_ID_BY_NAME[:service_item] }
                     },
                     {
                         label: 'Approver', name: 'approver', required: false, type: FIELD_TYPES[:auto_complete], filterable: true, visible: true,
                         field_options: { field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete], source_id: LOOKUP_ID_BY_NAME[:requester] }
                     },
                     {
                         label: 'Vendor Information', name: 'vendor_information', required: false, type: FIELD_TYPES[:text], filterable: true, visible: true,
                         field_options: {}
                     },
                     {
                         label: 'Category', name: 'category', required: false, type: FIELD_TYPES[:section], filterable: false, visible: true,
                         field_options: { field_type: FIELD_OPTIONS_FIELD_TYPE[:category_dep_dd],
                                          source_id: DD_SOURCE_ID_BY_NAME[:ticket], field_id: @account.ticket_fields.category_field.id },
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

    bo_title = 'Service Item Approvals'
    bo_description = 'This is a sample object to store additional information about the Items available on the Service Catalog such as designated Approvers, Vendor Information and Category. When a request for an item in this list is raised, you can use this information within the workflows to enrich your automations. Check out our sample workflow “Service Item Approvals/Routing with Custom Objects”'
    @system_user_id = @account.all_users.find_by(user_role: User::USER_TYPE_CODE[:system_user]).id

    entity_params = {
        title: bo_title,
        description: bo_description,
        fields: META_FIELDS + entity_fields
    }
    @lego_entity = create_lego_entity(entity_params, false)
    @lego_entity_id = @lego_entity.id

    Itil::BusinessObject.seed(:account_id, :title) do |s|
      s.account_id = @account.id
      s.lego_entity_id = @lego_entity_id
      s.title = bo_title
      s.description = bo_description
      s.last_updated_user_id = @system_user_id
    end
  end

  def self.get_entity_records
    [{
          item_name: "#{@account.catalog_items.find_by(name: 'Windows Laptop').id}",
          approver: "#{@account.users.find_by(email: 'andrea@freshservice.com').id}",
          vendor_information: 'Microsoft - sales@microsoft.com',
          agent_group: "#{@account.groups.find_by(name: 'Hardware Team').id}",
          category_dd1: "#{@account.category_picklist_values.find_by(value: 'Hardware').display_id}",
          bo_created_by: "#{@system_user_id}",
          bo_updated_by: "#{@system_user_id}",
          bo_created_at: time_now,
          bo_updated_at: time_now,
          bo_display_id: increment_record_display_id(@lego_entity.id)
      },
      {
          item_name: "#{@account.catalog_items.find_by(name: 'Apple MacBook').id}",
          approver: "#{@account.users.find_by(email: 'andrea@freshservice.com').id}",
          vendor_information: 'Apple-sales@apple.com',
          agent_group: "#{@account.groups.find_by(name: 'Hardware Team').id}",
          category_dd1: "#{@account.category_picklist_values.find_by(value: 'Hardware').display_id}",
          bo_created_by: "#{@system_user_id}",
          bo_updated_by: "#{@system_user_id}",
          bo_created_at: time_now,
          bo_updated_at: time_now,
          bo_display_id: increment_record_display_id(@lego_entity.id)
      },
      {
          item_name: "#{@account.catalog_items.find_by(name: 'Adobe Illustrator CC').id}",
          approver: "#{@account.users.find_by(email: 'jack@freshservice.com').id}",
          vendor_information: 'Adobe- sales@adobe.com',
          agent_group: "#{@account.groups.find_by(name: 'Service Request Fulfillment Team').id}",
          category_dd1: "#{@account.category_picklist_values.find_by(value: 'Software').display_id}",
          bo_created_by: "#{@system_user_id}",
          bo_updated_by: "#{@system_user_id}",
          bo_created_at: time_now,
          bo_updated_at: time_now,
          bo_display_id: increment_record_display_id(@lego_entity.id)
      },
      {
          item_name: "#{@account.catalog_items.find_by(name: 'Adobe Photoshop CS6').id}",
          approver: "#{@account.users.find_by(email: 'jack@freshservice.com').id}",
          vendor_information: 'Adobe- sales@adobe.com',
          agent_group: "#{@account.groups.find_by(name: 'Service Request Fulfillment Team').id}",
          category_dd1: "#{@account.category_picklist_values.find_by(value: 'Software').display_id}",
          bo_created_by: "#{@system_user_id}",
          bo_updated_by: "#{@system_user_id}",
          bo_created_at: time_now,
          bo_updated_at: time_now,
          bo_display_id: increment_record_display_id(@lego_entity.id)
      }
    ]
  end

  def self.create_requester
    user = @account.all_users.find_by(email: "jack@freshservice.com")
    unless user
      user = @account.users.build({:email => "jack@freshservice.com", :name => "Jack", :job_title => "CIO" })
      user.save
    end
  end

  def self.add_bo_records_fixture
    get_entity_records.each do |record_json|
      lego_record = Lego::LegoRecord.new({ entity_id: @lego_entity_id, data: record_json })
      lego_record.save
    end
  end

  create_requester
  begin
    unless Rails.env.test?
      create_bo_entity_fixture
      add_bo_records_fixture
    end
  rescue => e
    Rails.logger.info("rescue in business_object data seeding Exception: #{e&.class} Exception Message: #{e&.message}- backtrace- #{e&.backtrace}")
    puts "rescue in business_object data seeding Exception: #{e&.class} Exception Message: #{e&.message}- backtrace- #{e&.backtrace}"
  end

