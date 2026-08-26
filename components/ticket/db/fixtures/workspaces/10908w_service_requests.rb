# frozen_string_literal: true
def self.workspace_id
  Current.workspace_creation_seeding[:workspace_id]
end
template_type = Current.workspace_creation_seeding[:template_type]
def self.account
  Account.current
end

def self.workspace
  Workspace.current
end

def self.check_if_requester_present_else_create(user_email, first_name)
  users = account.all_users.where(email: ['andrea@freshservice.com', 'jack@freshservice.com']).pluck(:email, :id).to_h
  user = users[user_email]
  unless user
    user = account.users.build({email: user_email, first_name: first_name})
    user.save
  end
end

unless Workspace.current.try(:cloned_workspace?)
check_if_requester_present_else_create('jack@freshservice.com', 'Jack')
check_if_requester_present_else_create('andrea@freshservice.com', 'Andrea')

def self.seed_hr_sr_ws_data
  users = account.all_users.where(email: ['andrea@freshservice.com', 'jack@freshservice.com']).pluck(:email, :id).to_h
  user2_id = users['andrea@freshservice.com']
  user_id = users['jack@freshservice.com']
  return unless user_id

  payroll = workspace.catalog_items.where(name: 'Advance Payroll Request').pluck(:name, :id).to_h
  if payroll.present?
    ticket = Helpdesk::Ticket.seed(:account_id, :workspace_id, :subject) do |t|
      t.account_id = account.id
      t.subject = 'Request for Andrea: Advance Payroll Request'
      t.status = ::Ticket::TicketField::TicketStatus::OPEN
      t.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal]
      t.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]
      t.ticket_type = 'Service Request'
      t.requester_id = user_id
      t.workspace_id = workspace_id
    end

    Catalog::RequestedItem.seed_many(:account_id, :service_request_id,
       [{
         account_id: account.id,
         service_request_id: ticket.id,
         item_id: payroll['Advance Payroll Request'],
         is_parent: true,
         quantity: 1,
         stage: Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested],
         requested_item_value_attributes: {}
       }]
    )
  end

  employment_verification = workspace.catalog_items.where(name: 'Employment Verification Letter').pluck(:name, :id).to_h
  if employment_verification.present?
    ticket = Helpdesk::Ticket.seed(:account_id, :workspace_id, :subject) do |t|
      t.account_id = account.id
      t.subject = 'Request for Jack Smith: Employment Verification Letter'
      t.status = ::Ticket::TicketField::TicketStatus::OPEN
      t.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal]
      t.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]
      t.ticket_type = 'Service Request'
      t.requester_id = user_id
      t.workspace_id = workspace_id
    end
    Catalog::RequestedItem.seed_many(:account_id, :service_request_id,
       [{
          account_id: account.id,
          service_request_id: ticket.id,
          item_id: employment_verification['Employment Verification Letter'],
          is_parent: true,
          quantity: 1,
          stage: Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested],
          requested_item_value_attributes: {}
       }]
    )
  end
end

def self.seed_it_sr_ws_data
  users = account.all_users.where(email: ['andrea@freshservice.com', 'jack@freshservice.com']).pluck(:email, :id).to_h
  user_id = users['andrea@freshservice.com']
  return unless user_id

  wireless_mouse = workspace.catalog_items.where(name: 'Logitech Wireless Mouse').pluck(:name, :id).to_h
  if wireless_mouse.present?
    ticket = Helpdesk::Ticket.seed(:account_id, :workspace_id, :subject) do |t|
      t.account_id = account.id
      t.subject = 'Request for Andrea : Logitech Wireless Mouse'
      t.status = ::Ticket::TicketField::TicketStatus::OPEN
      t.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal]
      t.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]
      t.ticket_type = 'Service Request'
      t.requester_id = user_id
      t.workspace_id = workspace_id
    end
    Catalog::RequestedItem.seed_many(:account_id, :service_request_id,
      [{
        account_id: account.id,
        service_request_id: ticket.id,
        item_id: wireless_mouse['Logitech Wireless Mouse'],
        is_parent: true,
        quantity: 3,
        stage: Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested],
        requested_item_value_attributes: {}
      }]
    )
  end

  dell_monitor = workspace.catalog_items.where(name: 'Dell Monitor').pluck(:name, :id).to_h
  if dell_monitor.present?
    ticket = Helpdesk::Ticket.seed(:account_id, :workspace_id, :subject) do |t|
      t.account_id = account.id
      t.subject = 'Request for Andrea : Dell Monitor'
      t.status = ::Ticket::TicketField::TicketStatus::OPEN
      t.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal]
      t.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]
      t.ticket_type = 'Service Request'
      t.requester_id = user_id
      t.workspace_id = workspace_id
    end
    Catalog::RequestedItem.seed_many(:account_id, :service_request_id,
      [{
        account_id: account.id,
        service_request_id: ticket.id,
        item_id: dell_monitor['Dell Monitor'],
        is_parent: true,
        quantity: 1,
        stage: Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested],
        requested_item_value_attributes: {}
      }]
    )
  end
end

def self.seed_facilities_sr_ws_data
  users = account.all_users.where(email: ['andrea@freshservice.com', 'jack@freshservice.com']).pluck(:email, :id).to_h
  user_id = users['jack@freshservice.com']
  return unless user_id

  weekend_office_item = workspace.catalog_items.where(name: 'Weekend Office Access').pluck(:name, :id).to_h
  if weekend_office_item.present?
    ticket = Helpdesk::Ticket.seed(:account_id, :workspace_id, :subject) do |t|
      t.account_id = account.id
      t.subject = 'Request for Jack: Weekend Office Access'
      t.status = ::Ticket::TicketField::TicketStatus::OPEN
      t.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
      t.ticket_type = 'Service Request'
      t.requester_id = user_id
      t.workspace_id = workspace_id
    end
    Catalog::RequestedItem.seed_many(:account_id, :service_request_id,
      [{
        account_id: account.id,
        service_request_id: ticket.id,
        item_id: weekend_office_item['Weekend Office Access'],
        is_parent: true,
        quantity: 1,
        stage: Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested],
        requested_item_value_attributes: {}
      }]
    )
  end

  furniture_item = workspace.catalog_items.where(name: 'Furniture and Equipment Issues').pluck(:name, :id).to_h
  if furniture_item.present?
    ticket = Helpdesk::Ticket.seed(:account_id, :workspace_id, :subject) do |t|
      t.account_id = account.id
      t.subject = 'Request for Jack: Furniture and Equipment Issues'
      t.status = ::Ticket::TicketField::TicketStatus::OPEN
      t.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
      t.ticket_type = 'Service Request'
      t.requester_id = user_id
      t.workspace_id = workspace_id
    end
    Catalog::RequestedItem.seed_many(:account_id, :service_request_id,
      [{
        account_id: account.id,
        service_request_id: ticket.id,
        item_id: furniture_item['Furniture and Equipment Issues'],
        is_parent: true,
        quantity: 1,
        stage: Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested],
        requested_item_value_attributes: {}
      }]
    )
  end
end

def self.seed_legal_sr_ws_data
  users = account.all_users.where(email: ['andrea@freshservice.com', 'jack@freshservice.com']).pluck(:email, :id).to_h
  user_id = users['jack@freshservice.com']
  return unless user_id
  catalog_items_name = ['Non-Disclosure Agreement Review (Customer)']
  catalog_item_mapper = workspace.catalog_items.where(name: catalog_items_name).pluck(:name, :id).to_h
  return if catalog_item_mapper.blank?
  ticket = Helpdesk::Ticket.seed(:account_id, :workspace_id, :subject) do |t|
    t.account_id = account.id
    t.subject = 'Request for Andrea: NDA Review (Customer)'
    t.status = ::Ticket::TicketField::TicketStatus::OPEN
    t.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal]
    t.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]
    t.ticket_type = 'Service Request'
    t.requester_id = user_id
    t.workspace_id = workspace_id
  end

  Catalog::RequestedItem.seed_many(:account_id, :service_request_id,
                                  [{
                                      account_id: account.id,
                                      service_request_id: ticket.id,
                                      item_id: catalog_item_mapper['Non-Disclosure Agreement Review (Customer)'],
                                      is_parent: true,
                                      quantity: 1,
                                      stage: Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested],
                                      requested_item_value_attributes: {}
                                  }]
  )
end

def self.seed_finance_sr_ws_data
end

def self.seed_all_purpose_sr_ws_data
end

send("seed_#{template_type}_sr_ws_data")
end
