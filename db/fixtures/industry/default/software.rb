# frozen_string_literal: true
def self.account
  Account.current
end

def self.current_user
  User.current
end

APP_CATEGORY = ['IT Service Management', 'Office Suite']

def self.apps
  [
    { name: 'Freshservice', type: :saas, status: :managed, category: 'IT Service Management', publisher: 'Freshworks' },
    { name: 'Microsoft Office 365', type: :desktop, status: :managed, category: 'Office Suite', publisher: 'Microsoft' }
  ]
end

def self.app_users
  [
    { license: 'Freshservice Trial License', application: 'Freshservice' },
    { license: 'Microsoft O365 License', application: 'Microsoft Office 365' }
  ]
end

unless account.cmdb_applications.exists? || account.itam_powered_from_device42?

  Cmdb::ApplicationCategory.seed_many(
    :account_id,
    :name,
    APP_CATEGORY.map do |cat| {
      account_id: account.id,
      name: cat
    }
    end
  )

  cmdb_application_category_mapper = account.cmdb_application_categories.where(name: APP_CATEGORY).pluck(:name, :id).to_h
  itil_vendors_mapper = account.itil_vendors.where(name: %w[Freshworks Microsoft]).pluck(:name, :id).to_h

  Cmdb::Application.seed_many(
    :account_id,
    :name,
    apps.map do |app| {
      account_id: account.id,
      name: app[:name],
      application_type: Cmdb::Application::APP_TYPES.key(app[:type]),
      status_id: Cmdb::Application::STATUS_CODES.key(app[:status]),
      category_id: cmdb_application_category_mapper[app[:category]],
      manufacturer_id: itil_vendors_mapper[app[:publisher]],
      user_id: current_user&.id,
      workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
    }
    end
  )

  cmdb_application_mapper = account.cmdb_applications.where(name: ['Freshservice', 'Microsoft Office 365']).pluck(:name, :id).to_h

  Cmdb::ApplicationUser.seed_many(
    :account_id,
    :application_id,
    :user_id,
    app_users.map do |app_user| {
      account_id: account.id,
      application_id: cmdb_application_mapper[app_user[:application]],
      user_id:  current_user&.id,
      allocated_date: Time.zone.now.to_date,
      first_used: Time.zone.now.to_date,
      last_used: Time.zone.now.to_date
    }
    end
  )

  ci = account.config_items.find_by(name: "Andrea's Laptop")
  unless ci.nil?
    Cmdb::ApplicationInstallation.seed(:account_id, :config_item_id) do |app_instl|
      app_instl.account_id = account.id
      app_instl.config_item_id = ci.id
      app_instl.application_id = account.cmdb_applications.find_by(name: 'Microsoft Office 365').id
    end
  end

end
