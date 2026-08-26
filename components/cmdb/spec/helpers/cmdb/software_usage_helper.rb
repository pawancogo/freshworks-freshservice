# frozen_string_literal: true
module Cmdb::SoftwareUsageHelper
  def find_installation_by_name(app_name, item_id)
    app = Cmdb::Application.find_by(account_id: @account.id, name: app_name)
    Cmdb::ApplicationInstallation.find_by(account_id: @account.id, application_id: app.id, config_item_id: item_id)
  end

  def add_software_to_computer(config_item_id)
    app = FactoryBot.create(:cmdb_applications)
    Cmdb::ApplicationInstallation.create(account_id: @account.id, application_id: app.id, config_item_id: config_item_id)
    app
  end
end
