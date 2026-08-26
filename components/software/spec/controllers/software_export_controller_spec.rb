require_relative '../spec_helper'

RSpec.describe SoftwareExportController, type: :controller, v2_controller: true do
  include AttachmentHelper
  include Cmdb::ProductHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::VendorHelper
  include Cmdb::RedisClearHelper
  include Software::SoftwareExportUtils
  include Software::ApplicationUsersTestHelper
  setup :activate_authlogic
  routes { Software::Engine.routes }

  before do
    allow_any_instance_of(Cmdb::ExportCiRoleValidation).to receive(:valid?).and_return(true)
    remove_total_asset_key(@account)
    @account.reload
    login_admin
    Cmdb::Application.delete_all
    stub_attachment_virus_check
  end

  before_all do
    @module_type = "sam"
    create_cmdb_application_form
    Resque.inline = false
  end

  describe "#export CSV" do
    SoftwareExportController::EXPORT_TYPE_FIELDS.each do |export_type, export_param|
    it "should render success: false for #{export_type} without #{export_param}" do
      params = { export_type: export_type}
      post :export, params: params
      response.status.should be_eql(400)
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(false)
    end
    end

    it 'should export csv for all applications and render success true' do
      2.times do |n|
        app = create_cmdb_application(name: "test-#{n}", status: Cmdb::Application::STATUS_CODES.key(:managed), managed_by_id: User.first.id)
        2.times { app.sources << create_app_source }
      end
      create_cmdb_application(name: "test-#{Time.now.to_s}", status: Cmdb::Application::STATUS_CODES.key(:ignored), managed_by_id: User.first.id)
      apps = Cmdb::Application.includes(:manager, :sources)
      Sidekiq::Testing.inline! do
        params = { export_type: 'applications', filter: 'all'}
        post :export, params: params
      end
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      data_export.last_error.should be_nil
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig["GLOBAL_REGION"]})
      csv_array = CSV.parse(csv_content, headers: true)
      headers = Software::SoftwareExportUtils.application_csv_headers.reject { |x| x[:value] == 'workspace_name' }.map { |h| h[:label] }
      @account.cmdb_application_form.custom_fields.each do |field|
        headers << field.label
      end
      headers.should be_eql csv_array.to_a.first
      csv_array.each_with_index do |row, i|
        row["Software Name"].should be_eql apps[i].name
        row["Type"].should be_eql Cmdb::Application::APP_TYPES[apps[i].application_type].to_s.humanize
        row["Sources"].should be_eql apps[i].source_names.join(',')
        row["Managed By (Email)"].should be_eql apps[i].manager_email
      end
    end

    it 'should export csv for all applications without contract value when contract privilege is not present' do
      2.times do |n|
        app = create_cmdb_application(name: "test-#{n}", status: Cmdb::Application::STATUS_CODES.keys.sample, managed_by_id: User.first.id)
        2.times { app.sources << create_app_source }
      end
      # this role is not having view_contracts privilege
      role = @account.roles.find_by(name: 'Project Member')
      agent = add_agent(@account, {ticket_permission: 3, role_ids:["#{role.id}"]})
      log_in(agent)
      Sidekiq::Testing.inline! do
        params = { export_type: 'applications', filter: ActiveSupport::JSON.encode([{ "condition" => "workspace_id", "operator" => "is_in", "value" => "2" }])}
        post :export, params: params
      end
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      data_export.last_error.should be_nil
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig["GLOBAL_REGION"]})
      csv_array = CSV.parse(csv_content, headers: true)
      headers = Software::SoftwareExportUtils.application_csv_headers.map { |h| h[:label] }
      @account.cmdb_application_form.custom_fields.each do |field|
        headers << field.label
      end
      headers.should_not be_eql csv_array.to_a.first
      expect(csv_array.to_a.first).not_to include('contract Value')
    end

    it 'should export csv for all applications without filter in multi-workspace mode' do # in multi workspace mode, filter will be [] for all apps
      3.times do |n|
        create_cmdb_application(name: "test-#{n}", status: Cmdb::Application::STATUS_CODES.key(:ignored), app_type: Cmdb::Application::APP_TYPES.key(:saas))
      end
      2.times do |n|
        create_cmdb_application(name: "test-managed-#{n}", status: Cmdb::Application::STATUS_CODES.key(:managed), app_type: Cmdb::Application::APP_TYPES.key(:mobile))
      end
      allow_any_instance_of(Cmdb::ExportCiRoleValidation).to receive(:valid?).and_return(true)
      allow_any_instance_of(Cmdb::ExportCiRoleValidation).to receive(:privileged_ws_ids).and_return([2])
      apps = Cmdb::Application.where(status_id: [Cmdb::Application::STATUS_CODES.key(:ignored), Cmdb::Application::STATUS_CODES.key(:managed)], application_type: [Cmdb::Application::APP_TYPES.key(:saas), Cmdb::Application::APP_TYPES.key(:mobile)])
      Sidekiq::Testing.inline! do
        params = { export_type: 'applications', filter: '[]'}
        post :export, params: params
      end
      response_hash = JSON.parse(response.body)
      response_hash['success'].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      data_export.last_error.should be_nil
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig['GLOBAL_REGION']})
      csv_array = CSV.parse(csv_content, headers: true)
      apps.size.should be_eql csv_array.size
      csv_array.each_with_index do |row, i|
        row['Software Name'].should be_eql apps[i].name
      end
    end

    it 'should export csv for all applications without filter in single-workspace mode' do # in single workspace mode, filter will be 'all' for all apps
      3.times do |n|
        create_cmdb_application(name: "test-#{n}", status: Cmdb::Application::STATUS_CODES.key(:ignored), app_type: Cmdb::Application::APP_TYPES.key(:saas))
      end
      2.times do |n|
        create_cmdb_application(name: "test-managed-#{n}", status: Cmdb::Application::STATUS_CODES.key(:managed), app_type: Cmdb::Application::APP_TYPES.key(:mobile))
      end
      allow_any_instance_of(Cmdb::ExportCiRoleValidation).to receive(:valid?).and_return(true)
      allow_any_instance_of(Cmdb::ExportCiRoleValidation).to receive(:privileged_ws_ids).and_return([2])
      apps = Cmdb::Application.where(status_id: [Cmdb::Application::STATUS_CODES.key(:ignored), Cmdb::Application::STATUS_CODES.key(:managed)], application_type: [Cmdb::Application::APP_TYPES.key(:saas), Cmdb::Application::APP_TYPES.key(:mobile)])
      Sidekiq::Testing.inline! do
        params = { export_type: 'applications', filter: 'all'}
        post :export, params: params
      end
      response_hash = JSON.parse(response.body)
      response_hash['success'].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      data_export.last_error.should be_nil
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig['GLOBAL_REGION']})
      csv_array = CSV.parse(csv_content, headers: true)
      apps.size.should be_eql csv_array.size
      csv_array.each_with_index do |row, i|
        row['Software Name'].should be_eql apps[i].name
      end
    end

    it 'should export applications based on default fields filter conditions' do
      3.times do |n|
        create_cmdb_application(name: "test-#{n}", status: Cmdb::Application::STATUS_CODES.key(:ignored), app_type: Cmdb::Application::APP_TYPES.key(:saas))
      end
      2.times do |n|
        create_cmdb_application(name: "test-managed-#{n}", status: Cmdb::Application::STATUS_CODES.key(:managed), app_type: Cmdb::Application::APP_TYPES.key(:mobile))
      end
      apps = Cmdb::Application.where(status_id: [Cmdb::Application::STATUS_CODES.key(:ignored), Cmdb::Application::STATUS_CODES.key(:managed)], application_type: [Cmdb::Application::APP_TYPES.key(:saas), Cmdb::Application::APP_TYPES.key(:mobile)])
      filter_param = [{condition:'status_id', operator:'is_in', value:'managed,ignored'}, {condition:'application_type', operator:'is_in', value:'saas,mobile'}]
      Sidekiq::Testing.inline! do
        params = { export_type: 'applications', filter: ActiveSupport::JSON.encode(filter_param)}
        post :export, params: params
      end
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      data_export.last_error.should be_nil
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig["GLOBAL_REGION"]})
      csv_array = CSV.parse(csv_content, headers: true)
      apps.size.should be_eql csv_array.size
      csv_array.each_with_index do |row, i|
        row['Software Name'].should be_eql apps[i].name
      end
    end

    it 'should export applications based on custom and default fields filter conditions' do
      3.times do |n|
        create_cmdb_application(name: "test-#{n}", status: Cmdb::Application::STATUS_CODES.key(:managed), app_type: Cmdb::Application::APP_TYPES.key(:saas), custom_field_data: {'cf_authentication' => n + 1})
      end
      2.times do |n|
        create_cmdb_application(name: "test-managed-#{n}", status: Cmdb::Application::STATUS_CODES.key(:ignored), app_type: Cmdb::Application::APP_TYPES.key(:mobile))
      end
      apps = Cmdb::Application.joins('left join cmdb_application_field_data on cmdb_application_field_data.application_id = cmdb_applications.id and cmdb_application_field_data.account_id = cmdb_applications.account_id').where(status_id: Cmdb::Application::STATUS_CODES.key(:managed), application_type: Cmdb::Application::APP_TYPES.key(:saas), cmdb_application_field_data: {cf_number01: [1, 2, 3]})
      filter_param = [{condition:'status_id', operator:'is_in', value:'managed'}, {condition:'application_type', operator:'is_in', value:'saas'}, {condition:'cf_authentication', operator:'is_in', value:'1,2,3', data:'cf_authentication-1,cf_authentication-2,cf_authentication-3'}]
      Sidekiq::Testing.inline! do
        params = { export_type: 'applications', filter: ActiveSupport::JSON.encode(filter_param)}
        post :export, params: params
      end
      response_hash = JSON.parse(response.body)
      response_hash['success'].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig["GLOBAL_REGION"]})
      csv_array = CSV.parse(csv_content, headers: true)
      headers = Software::SoftwareExportUtils.application_csv_headers.reject { |x| x[:value] == 'workspace_name' }.map { |h| h[:label] }
      @account.cmdb_application_form.custom_fields.each do |field|
        headers << field.label
      end
      headers.should be_eql csv_array.to_a.first
      authen_choice = %w(okta azure suite)
      csv_array.each_with_index do |row, i|
        row['Software Name'].should be_eql apps[i].name
        row['Type'].should be_eql Cmdb::Application::APP_TYPES[apps[i].application_type].to_s.humanize
        row['Authentication'].should be_eql authen_choice[i]
      end
    end

    it "should export csv for application installations and render success true" do
      app = create_cmdb_application(name: "testapp", status: Cmdb::Application::STATUS_CODES.key(:managed))
      3.times do |n|
        asset = create_config_item(name: "installation_#{n}", ci_type_id: @account.ci_types.laptop)
        app.application_installations.create(config_item_id: asset.id, installed_date: (Time.zone.now - rand(5).days))
      end
      app_installations = app.application_installations.includes(:config_item)
      Sidekiq::Testing.inline! do
        params = { export_type: "application_installations", application_id: app.id}
        post :export, params: params
      end
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application_installation]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      data_export.last_error.should be_nil
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig["GLOBAL_REGION"]})
      csv_array = CSV.parse(csv_content, headers: true)
      headers = Software::SoftwareExportUtils.application_installation_csv_headers.map { |h| h[:label] }
      headers.should be_eql csv_array.to_a.first
      csv_array.each_with_index do |row, i|
        row["Device Name"].should be_eql app_installations[i].device_name
        row["Installation Date"].to_date.should be_eql app_installations[i].installed_date.to_date
        row["User (Name)"].should be_eql app_installations[i].device_used_by
      end
    end

    it 'should export csv for application installations and render success true' do
      app = create_cmdb_application(name: "testapp", status: Cmdb::Application::STATUS_CODES.key(:managed))
      3.times do |n|
        asset = create_config_item(name: "installation_#{n}", ci_type_id: @account.ci_types.laptop)
        app.application_installations.create(config_item_id: asset.id, installed_date: (Time.zone.now - rand(5).days))
      end
      allow_any_instance_of(Cmdb::ExportCiRoleValidation).to receive(:valid?).and_return(true)
      allow_any_instance_of(Cmdb::ExportCiRoleValidation).to receive(:privileged_ws_ids).and_return([2])
      app_installations = app.application_installations.includes(:config_item)
      Sidekiq::Testing.inline! do
        params = { export_type: "application_installations", application_id: app.id}
        post :export, params: params
      end
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application_installation]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      data_export.last_error.should be_nil
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig["GLOBAL_REGION"]})
      csv_array = CSV.parse(csv_content, headers: true)
      headers = Software::SoftwareExportUtils.application_installation_csv_headers.map { |h| h[:label] }
      headers.should be_eql csv_array.to_a.first
      csv_array.each_with_index do |row, i|
        row["Device Name"].should be_eql app_installations[i].device_name
        row["Installation Date"].to_date.should be_eql app_installations[i].installed_date.to_date
        row["User (Name)"].should be_eql app_installations[i].device_used_by
      end
    end

    it "should export csv for application users and render success true" do
      app = create_cmdb_application(name: "testapp", status: Cmdb::Application::STATUS_CODES.key(:managed))
      3.times do |_n|
        user = add_new_user(@account)
        cntr = create_contract(vendor_id: create_itil_vendor.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source] , application_id: app.id, current_data_attributes: { license_count: 5})
        app_user = app.application_users.create(user_id: user.id, contract_id: cntr.id)
        2.times { app_user.sources.create(value: Faker::Lorem.characters(number: 15)) }
      end
      app_users = app.application_users.includes(:user, :sources)
      Sidekiq::Testing.inline! do
        params = { export_type: "application_users", application_id: app.id}
        post :export, params: params
      end
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application_user]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      data_export.last_error.should be_nil
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig["GLOBAL_REGION"]})
      csv_array = CSV.parse(csv_content, headers: true)
      headers = Software::SoftwareExportUtils.application_user_csv_headers.map { |h| h[:label] }
      headers.should be_eql csv_array.to_a.first
      csv_array.each_with_index do |row, i|
        row["User (Name)"].should be_eql app_users[i].user_name
        row["Contract Name"].should be_eql app_users[i].license_name
        row["Sources"].should be_eql app_users[i].source_names.join(',')
        row["Assigned On Date"].to_date.should be_eql app_users[i].allocated_date.to_date
      end
    end

    it "should export csv for application users and render success true for staleness as true" do
      app = create_cmdb_application(name: "testapp", status: Cmdb::Application::STATUS_CODES.key(:managed))
      3.times do
        user = add_new_user(@account)
        cntr = create_contract(vendor_id: create_itil_vendor.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source] , application_id: app.id, current_data_attributes: { license_count: 5})
        app_user = app.application_users.create(user_id: user.id, contract_id: cntr.id)
        2.times { app_user.sources.create(value: Faker::Lorem.characters(number: 15)) }
        app_user.update(staleness: true)
        app_user.save
      end
      app_users = app.application_users.includes(:user, :sources)
      Sidekiq::Testing.inline! do
        params = { export_type: "application_users", application_id: app.id}
        post :export, params: params
      end
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application_user]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      data_export.last_error.should be_nil
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig["GLOBAL_REGION"]})
      csv_array = CSV.parse(csv_content, headers: true)
      headers = Software::SoftwareExportUtils.application_user_csv_headers.map { |h| h[:label] }
      headers.should be_eql csv_array.to_a.first
      csv_array.each_with_index do |row, i|
        row["User (Name)"].should be_eql app_users[i].user_name
        row["Contract Name"].should be_eql app_users[i].license_name
        row["Sources"].should be_eql app_users[i].source_names.join(',')
        row["Assigned On Date"].to_date.should be_eql app_users[i].allocated_date.to_date
      end
    end

    it "should export csv for application users and render success true for staleness as false" do
      app = create_cmdb_application(name: "testapp", status: Cmdb::Application::STATUS_CODES.key(:managed))
      3.times do
        user = add_new_user(@account)
        cntr = create_contract(vendor_id: create_itil_vendor.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source] , application_id: app.id, current_data_attributes: { license_count: 5})
        app_user = app.application_users.create(user_id: user.id, contract_id: cntr.id)
        2.times { app_user.sources.create(value: Faker::Lorem.characters(number: 15)) }
        app_user.update(staleness: false)
        app_user.save
      end
      app_users = app.application_users.includes(:user, :sources)
      Sidekiq::Testing.inline! do
        params = { export_type: "application_users", application_id: app.id}
        post :export, params: params
      end
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application_user]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      data_export.last_error.should be_nil
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig["GLOBAL_REGION"]})
      csv_array = CSV.parse(csv_content, headers: true)
      headers = Software::SoftwareExportUtils.application_user_csv_headers.map { |h| h[:label] }
      headers.should be_eql csv_array.to_a.first
      csv_array.each_with_index do |row, i|
        row["User (Name)"].should be_eql app_users[i].user_name
        row["Contract Name"].should be_eql app_users[i].license_name
        row["Sources"].should be_eql app_users[i].source_names.join(',')
        row["Assigned On Date"].to_date.should be_eql app_users[i].allocated_date.to_date
      end
    end

    it "should export csv for application users without license name when contract privilege is not present" do
      app = create_cmdb_application(name: "testapp", status: Cmdb::Application::STATUS_CODES.key(:managed))
      3.times do
        user = add_new_user(@account)
        cntr = create_contract(vendor_id: create_itil_vendor.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source] , application_id: app.id, current_data_attributes: { license_count: 5})
        app_user = app.application_users.create(user_id: user.id, contract_id: cntr.id)
        2.times { app_user.sources.create(value: Faker::Lorem.characters(number: 15)) }
      end
      # this role is not having view_contracts privilege
      role = @account.roles.find_by(name: 'Project Member')
      agent = add_agent(@account, {ticket_permission: 3, role_ids:["#{role.id}"]})
      log_in(agent)
      Sidekiq::Testing.inline! do
        params = { export_type: "application_users", application_id: app.id}
        post :export, params: params
      end
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application_user]).last
      data_export.last_error.should be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig["GLOBAL_REGION"]})
      csv_array = CSV.parse(csv_content, headers: true)
      headers = Software::SoftwareExportUtils.application_user_csv_headers.map { |h| h[:label] }
      headers.should_not be_eql csv_array.to_a.first
      expect(csv_array.to_a.first).not_to include('Contract Name')
    end

    it "should export csv for micrsoft 365 saas application users with additional data and render success true" do
      app_name = 'microsoft 365'
      additional_data = construct_saas_app_user_additional_data(app_name, true)
      allow_any_instance_of(Cmdb::Application).to receive(:lookup_name).and_return(app_name)
      app = create_cmdb_application(name: app_name, status: Cmdb::Application::STATUS_CODES.key(:managed), application_type: Cmdb::Application::APP_TYPES.key(:saas))
      3.times do
        user = add_new_user(@account)
        cntr = create_contract(vendor_id: create_itil_vendor.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source] , application_id: app.id, current_data_attributes: { license_count: 5})
        app_user = app.application_users.create(user_id: user.id, contract_id: cntr.id)
        2.times { app_user.sources.create(value: Faker::Lorem.characters(number: 15)) }
        app_user.additional_data = create_cmdb_application_user_additional_data({application_user_id: app_user.id, data: additional_data})
      end
      app_users = app.application_users.includes(:user, :sources)
      Sidekiq::Testing.inline! do
        params = { export_type: "application_users", application_id: app.id}
        post :export, params: params
      end
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application_user]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      data_export.last_error.should be_nil
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig["GLOBAL_REGION"]})
      csv_array = CSV.parse(csv_content, headers: true)
      headers = Software::SoftwareExportUtils.application_user_csv_headers.map { |h| h[:label] }
      usage_fields = Software::SoftwareExportUtils::microsoft_365_application_user_csv_headers
      usage_headers = usage_fields.map { |h| h[:label] }
      (headers + usage_headers).should be_eql csv_array.to_a.first
      csv_array.each_with_index do |row, i|
        row["User (Name)"].should be_eql app_users[i].user_name
        row["Contract Name"].should be_eql app_users[i].license_name
        row["Sources"].should be_eql app_users[i].source_names.join(',')
        row["Assigned On Date"].to_date.should be_eql app_users[i].allocated_date.to_date
        usage_fields.each do |usage_field|
          row[usage_field[:label]].should be_eql "#{app_users[i].fixed_usage_columns_data[usage_field[:value]]&.join(',')}"
        end
      end
    end

    it "should export csv for saas application users with additional data and render success true" do
      app_name = 'zoom'
      additional_data = construct_saas_app_user_additional_data(app_name)
      allow_any_instance_of(Cmdb::Application).to receive(:lookup_name).and_return(app_name)
      app = create_cmdb_application(name: app_name, status: Cmdb::Application::STATUS_CODES.key(:managed), application_type: Cmdb::Application::APP_TYPES.key(:saas))
      3.times do
        user = add_new_user(@account)
        cntr = create_contract(vendor_id: create_itil_vendor.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source] , application_id: app.id, current_data_attributes: { license_count: 5})
        app_user = app.application_users.create(user_id: user.id, contract_id: cntr.id)
        2.times { app_user.sources.create(value: Faker::Lorem.characters(number: 15)) }
        app_user.additional_data = create_cmdb_application_user_additional_data({application_user_id: app_user.id, data: additional_data})
      end
      app_users = app.application_users.includes(:user, :sources)
      Sidekiq::Testing.inline! do
        params = { export_type: "application_users", application_id: app.id}
        post :export, params: params
      end
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application_user]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      data_export.last_error.should be_nil
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig["GLOBAL_REGION"]})
      csv_array = CSV.parse(csv_content, headers: true)
      headers = Software::SoftwareExportUtils.application_user_csv_headers.map { |h| h[:label] }
      usage_fields = Software::SoftwareExportUtils::application_user_additional_fields_csv_headers(app_name)
      usage_headers = usage_fields.map { |h| h[:label] }
      (headers + usage_headers).should be_eql csv_array.to_a.first
      csv_array.each_with_index do |row, i|
        row["User (Name)"].should be_eql app_users[i].user_name
        row["Contract Name"].should be_eql app_users[i].license_name
        row["Sources"].should be_eql app_users[i].source_names.join(',')
        row["Assigned On Date"].to_date.should be_eql app_users[i].allocated_date.to_date
        usage_fields.each do |usage_field|
          value = app_users[i].fixed_usage_columns_data[usage_field[:value]]
          comparison_value = value.is_a?(Array) ? value.first : value
          row[usage_field[:label]].should be_eql "#{comparison_value}"
        end
      end
    ensure
    end

    it "should export csv for saas application users with additional data with a array field and render success true" do
      app_name = 'docusign'
      additional_data = construct_saas_app_user_additional_data(app_name)
      allow_any_instance_of(Cmdb::Application).to receive(:lookup_name).and_return(app_name)
      app = create_cmdb_application(name: app_name, status: Cmdb::Application::STATUS_CODES.key(:managed), application_type: Cmdb::Application::APP_TYPES.key(:saas))
      3.times do
        user = add_new_user(@account)
        cntr = create_contract(vendor_id: create_itil_vendor.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source] , application_id: app.id, current_data_attributes: { license_count: 5})
        app_user = app.application_users.create(user_id: user.id, contract_id: cntr.id)
        2.times { app_user.sources.create(value: Faker::Lorem.characters(number: 15)) }
        app_user.additional_data = create_cmdb_application_user_additional_data({application_user_id: app_user.id, data: additional_data})
      end
      app_users = app.application_users.includes(:user, :sources)
      Sidekiq::Testing.inline! do
        params = { export_type: "application_users", application_id: app.id}
        post :export, params: params
      end
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application_user]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      data_export.last_error.should be_nil
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig["GLOBAL_REGION"]})
      csv_array = CSV.parse(csv_content, headers: true)
      csv_array.each_with_index do |row, i|
        row["User (Name)"].should be_eql app_users[i].user_name
        row["Contract Name"].should be_eql app_users[i].license_name
        row["Sources"].should be_eql app_users[i].source_names.join(',')
        row["Assigned On Date"].to_date.should be_eql app_users[i].allocated_date.to_date
      end
    end

    it "should export csv for saas application users with additional data with a array field with flag and render success true" do
      app_name = 'docusign'
      additional_data = construct_saas_app_user_additional_data(app_name)
      allow_any_instance_of(Cmdb::Application).to receive(:lookup_name).and_return(app_name)
      app = create_cmdb_application(name: app_name, status: Cmdb::Application::STATUS_CODES.key(:managed), application_type: Cmdb::Application::APP_TYPES.key(:saas))
      3.times do
        user = add_new_user(@account)
        cntr = create_contract(vendor_id: create_itil_vendor.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source] , application_id: app.id, current_data_attributes: { license_count: 5})
        app_user = app.application_users.create(user_id: user.id, contract_id: cntr.id)
        2.times { app_user.sources.create(value: Faker::Lorem.characters(number: 15)) }
        app_user.additional_data = create_cmdb_application_user_additional_data({application_user_id: app_user.id, data: additional_data})
      end
      app_users = app.application_users.includes(:user, :sources)
      Sidekiq::Testing.inline! do
        params = { export_type: "application_users", application_id: app.id}
        post :export, params: params
      end
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application_user]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      data_export.last_error.should be_nil
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig["GLOBAL_REGION"]})
      csv_array = CSV.parse(csv_content, headers: true)
      headers = Software::SoftwareExportUtils.application_user_csv_headers.map { |h| h[:label] }
      usage_fields = Software::SoftwareExportUtils::application_user_additional_fields_csv_headers(app_name)
      usage_headers = usage_fields.map { |h| h[:label] }
      (headers + usage_headers).should be_eql csv_array.to_a.first
      csv_array.each_with_index do |row, i|
        row["User (Name)"].should be_eql app_users[i].user_name
        row["Contract Name"].should be_eql app_users[i].license_name
        row["Sources"].should be_eql app_users[i].source_names.join(',')
        row["Assigned On Date"].to_date.should be_eql app_users[i].allocated_date.to_date
        usage_fields.each do |usage_field|
          field_value = app_users[i].fixed_usage_columns_data[usage_field[:value]]
          row[usage_field[:label]].should be_eql "#{field_value.is_a?(Array) ? field_value.join(',') : field_value}"
        end
      end
    ensure
    end

    it "should export csv for saas application users without lookup_name and render success true" do
      app_name = 'docusign'
      additional_data = construct_saas_app_user_additional_data(app_name)
      app = create_cmdb_application(name: app_name, status: Cmdb::Application::STATUS_CODES.key(:managed), application_type: Cmdb::Application::APP_TYPES.key(:saas))
      3.times do
        user = add_new_user(@account)
        cntr = create_contract(vendor_id: create_itil_vendor.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source] , application_id: app.id, current_data_attributes: { license_count: 5})
        app_user = app.application_users.create(user_id: user.id, contract_id: cntr.id)
        2.times { app_user.sources.create(value: Faker::Lorem.characters(number: 15)) }
        app_user.additional_data = create_cmdb_application_user_additional_data({application_user_id: app_user.id, data: additional_data})
      end
      Sidekiq::Testing.inline! do
        params = { export_type: "application_users", application_id: app.id}
        post :export, params: params
      end
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application_user]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      data_export.last_error.should be_nil
    end

    it "should throw error on export csv for saas application users with deleted application and render success false" do
      app_name = 'docusign'
      app = create_cmdb_application(name: app_name, status: Cmdb::Application::STATUS_CODES.key(:managed), application_type: Cmdb::Application::APP_TYPES.key(:saas))
      Sidekiq::Testing.inline! do
        params = { export_type: "application_users", application_id: app.id}
        app.destroy
        post :export, params: params
      end
      response.status.should be_eql(404)
    end

    it "should export csv for non-discovered saas application users with additional data and render success true" do
      app_name = 'testapp'
      additional_data = construct_saas_app_user_additional_data(app_name)
      allow_any_instance_of(Cmdb::Application).to receive(:lookup_name).and_return(app_name)
      app = create_cmdb_application(name: app_name, status: Cmdb::Application::STATUS_CODES.key(:managed), application_type: Cmdb::Application::APP_TYPES.key(:saas))
      3.times do
        user = add_new_user(@account)
        cntr = create_contract(vendor_id: create_itil_vendor.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source] , application_id: app.id, current_data_attributes: { license_count: 5})
        app_user = app.application_users.create(user_id: user.id, contract_id: cntr.id)
        2.times { app_user.sources.create(value: Faker::Lorem.characters(number: 15)) }
        app_user.additional_data = create_cmdb_application_user_additional_data({application_user_id: app_user.id, data: additional_data})
      end
      app_users = app.application_users.includes(:user, :sources)
      Sidekiq::Testing.inline! do
        params = { export_type: "application_users", application_id: app.id}
        post :export, params: params
      end
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application_user]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      data_export.last_error.should be_nil
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig["GLOBAL_REGION"]})
      csv_array = CSV.parse(csv_content, headers: true)
      headers = Software::SoftwareExportUtils.application_user_csv_headers.map { |h| h[:label] }
      headers.should be_eql csv_array.to_a.first
      csv_array.each_with_index do |row, i|
        row["User (Name)"].should be_eql app_users[i].user_name
        row["Contract Name"].should be_eql app_users[i].license_name
        row["Sources"].should be_eql app_users[i].source_names.join(',')
        row["Assigned On Date"].to_date.should be_eql app_users[i].allocated_date.to_date
      end
    ensure
    end

    it "should export csv for saas application users with additional data and usage percentage then render success true" do
      @account.features.saas_app_management.create
      app_name = 'zoom'
      additional_data = construct_saas_app_user_additional_data(app_name)
      allow_any_instance_of(Cmdb::Application).to receive(:lookup_name).and_return(app_name)
      app = create_cmdb_application(name: app_name, status: Cmdb::Application::STATUS_CODES.key(:managed), application_type: Cmdb::Application::APP_TYPES.key(:saas))
      3.times do
        user = add_new_user(@account)
        cntr = create_contract(vendor_id: create_itil_vendor.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source] , application_id: app.id, current_data_attributes: { license_count: 5})
        app_user = app.application_users.create(user_id: user.id, contract_id: cntr.id)
        2.times { app_user.sources.create(value: Faker::Lorem.characters(number: 15)) }
        app_user.additional_data = create_cmdb_application_user_additional_data({application_user_id: app_user.id, data: additional_data})
      end
      app_users = app.application_users.includes(:user, :sources)
      Sidekiq::Testing.inline! do
        params = { export_type: "application_users", application_id: app.id}
        post :export, params: params
      end
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application_user]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      data_export.last_error.should be_nil
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig["GLOBAL_REGION"]})
      csv_array = CSV.parse(csv_content, headers: true)
      headers = Software::SoftwareExportUtils.application_user_csv_headers.map { |h| h[:label] }
      usage_percentage_header = Software::SoftwareExportUtils::application_user_usage_percentage_field_csv_headers.map { |h| h[:label] }
      usage_fields = Software::SoftwareExportUtils::application_user_additional_fields_csv_headers(app_name)
      usage_headers = usage_fields.map { |h| h[:label] }
      (headers + usage_percentage_header + usage_headers).should be_eql csv_array.to_a.first
      csv_array.each_with_index do |row, i|
        row["User (Name)"].should be_eql app_users[i].user_name
        row["Contract Name"].should be_eql app_users[i].license_name
        row["Sources"].should be_eql app_users[i].source_names.join(',')
        row["Assigned On Date"].to_date.should be_eql app_users[i].allocated_date.to_date
        row["Usage %"].should be_eql app_users[i].usage_percentage.to_s
        usage_fields.each do |usage_field|
          value = app_users[i].fixed_usage_columns_data[usage_field[:value]]
          comparison_value = value.is_a?(Array) ? value.first : value
          row[usage_field[:label]].should be_eql "#{comparison_value}"
        end
      end
    ensure
      @account.features.saas_app_management.destroy
    end

    it "should export csv for asset installations and render success true" do
      asset = create_config_item(name: "sam_asset", ci_type_id: @account.ci_types.laptop)
      3.times do |n|
        app = create_cmdb_application(name: "testapp#{n}", status: 3)
        asset.application_installations.create(application_id: app.id, installed_date: (Time.zone.now - rand(5).days))
      end
      asset_installations = asset.application_installations.includes(:application)
      Sidekiq::Testing.inline! do
        params = { export_type: "asset_installations", asset_id: asset.display_id}
        post :export, params: params
      end
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:asset_installation]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      data_export.last_error.should be_nil
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig["GLOBAL_REGION"]})
      csv_array = CSV.parse(csv_content, headers: true)
      headers = Software::SoftwareExportUtils.asset_installation_csv_headers.map { |h| h[:label] }
      headers.should be_eql csv_array.to_a.first
      csv_array.each_with_index do |row, i|
        row["Software Name"].should be_eql asset_installations[i].application_name
        row["Status"].should be_eql "Managed"
        row["Installation Date"].to_date.should be_eql asset_installations[i].installed_date.to_date
      end
    end

    it 'should export csv for asset installations and render success true' do
      asset = create_config_item(name: "sam_asset", ci_type_id: @account.ci_types.laptop)
      3.times do |n|
        app = create_cmdb_application(name: "testapp#{n}", status: 3)
        asset.application_installations.create(application_id: app.id, installed_date: (Time.zone.now - rand(5).days))
      end
      allow_any_instance_of(Cmdb::ExportCiRoleValidation).to receive(:valid?).and_return(true)
      allow_any_instance_of(Cmdb::ExportCiRoleValidation).to receive(:privileged_ws_ids).and_return([2])
      asset_installations = asset.application_installations.includes(:application)
      Sidekiq::Testing.inline! do
        params = { export_type: "asset_installations", asset_id: asset.display_id}
        post :export, params: params
      end
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:asset_installation]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      data_export.last_error.should be_nil
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig["GLOBAL_REGION"]})
      csv_array = CSV.parse(csv_content, headers: true)
      headers = Software::SoftwareExportUtils.asset_installation_csv_headers.map { |h| h[:label] }
      headers.should be_eql csv_array.to_a.first
      csv_array.each_with_index do |row, i|
        row["Software Name"].should be_eql asset_installations[i].application_name
        row["Status"].should be_eql "Managed"
        row["Installation Date"].to_date.should be_eql asset_installations[i].installed_date.to_date
      end
    end

    it "should export data ignoring the stale entries in application installations" do
      app = create_cmdb_application(name: "testapp", status: Cmdb::Application::STATUS_CODES.key(:managed))
      valid_asset = create_config_item(name: "valid installation", ci_type_id: @account.ci_types.laptop)
      app.application_installations.create(config_item_id: valid_asset.id, installed_date: (Time.zone.now - rand(5).days))
      2.times do |n|
        asset = create_config_item(name: "invalid installation_#{n}", ci_type_id: @account.ci_types.laptop)
        app.application_installations.create(config_item_id: asset.id, installed_date: (Time.zone.now - rand(5).days))
        asset.delete
      end
      Sidekiq::Testing.inline! do
        params = { export_type: "application_installations", application_id: app.id}
        post :export, params: params
      end
      app_installations = app.application_installations.joins(:config_item).includes(:config_item)
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application_installation]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      data_export.last_error.should be_nil
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig["GLOBAL_REGION"]})
      csv_array = CSV.parse(csv_content, headers: true)
      csv_array.size.should be_eql 1
      headers = Software::SoftwareExportUtils.application_installation_csv_headers.map { |h| h[:label] }
      headers.should be_eql csv_array.to_a.first
      csv_array.each_with_index do |row, i|
        expect(row["Device Name"]).to eq valid_asset.name
        expect(row["Installation Date"].to_date).to eq app_installations[i].installed_date.to_date
        expect(row["User (Name)"]).to eq app_installations[i].device_used_by
      end
    end

    it "should export data ignoring the stale entries in asset installations" do
      asset = create_config_item(name: "asset #{DateTime.now}", ci_type_id: @account.ci_types.laptop)
      valid_app = create_cmdb_application(name: "valid app", status: 3)
      asset.application_installations.create(application_id: valid_app.id, installed_date: (Time.zone.now - rand(5).days))
      2.times do |n|
        app = create_cmdb_application(name: "invalid app #{n}", status: 3)
        asset.application_installations.create(application_id: app.id, installed_date: (Time.zone.now - rand(5).days))
        app.delete
      end
      asset_installations = asset.application_installations.joins(:application).includes(:application)
      Sidekiq::Testing.inline! do
        params = { export_type: "asset_installations", asset_id: asset.display_id}
        post :export, params: params
      end
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:asset_installation]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      data_export.last_error.should be_nil
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig["GLOBAL_REGION"]})
      csv_array = CSV.parse(csv_content, headers: true)
      csv_array.size.should be_eql 1
      headers = Software::SoftwareExportUtils.asset_installation_csv_headers.map { |h| h[:label] }
      headers.should be_eql csv_array.to_a.first
      csv_array.each_with_index do |row, i|
        expect(row["Software Name"]).to eq valid_app.name
        expect(row["Status"]).to eq valid_app.status_name
        expect(row["Installation Date"].to_date).to eq asset_installations[i].installed_date.to_date
      end
    end

    it "should export data ignoring the stale entries in application users" do
      app = create_cmdb_application(name: "testapp", status: Cmdb::Application::STATUS_CODES.key(:managed))
      valid_user = add_new_user(@account)
      vendor = create_itil_vendor
      cntr = create_contract(vendor_id: vendor.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source] , application_id: app.id, current_data_attributes: { license_count: 5})
      app_user = app.application_users.create(user_id: valid_user.id, contract_id: cntr.id)
      2.times do
        user = add_new_user(@account)
        cntr = create_contract(vendor_id: vendor.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source] , application_id: app.id, current_data_attributes: { license_count: 5})
        app_user = app.application_users.create(user_id: user.id, contract_id: cntr.id)
        2.times { app_user.sources.create(value: Faker::Lorem.characters(number: 15)) }
        user.delete
      end
      app_users = app.application_users.joins(:user).includes(:user, :sources)
      Sidekiq::Testing.inline! do
        params = { export_type: "application_users", application_id: app.id}
        post :export, params: params
      end
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(true)
      data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application_user]).last
      data_export.should_not be_nil
      data_export.status.should be_eql(DataExport::EXPORT_STATUS[:completed])
      data_export.last_error.should be_nil
      csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, {region: PodConfig["GLOBAL_REGION"]})
      csv_array = CSV.parse(csv_content, headers: true)
      csv_array.size.should be_eql 1
      headers = Software::SoftwareExportUtils.application_user_csv_headers.map { |h| h[:label] }
      headers.should be_eql csv_array.to_a.first
      csv_array.each_with_index do |row, i|
        expect(row["User (Name)"]).to eq valid_user.name
        expect(row["Contract Name"]).to eq app_users[i].license_name
        expect(row["Sources"]).to eq app_users[i].source_names.join(',')
        expect(row["Assigned On Date"].to_date).to eq app_users[i].allocated_date.to_date
      end
    end

    it "should render success: false for invalid export type" do
      params = { export_type: "asset"}
      post :export, params: params
      response.status.should be_eql(400)
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(false)
    end

    it "should check for view ci privilege" do
      allow_any_instance_of(User).to receive(:privilege?).and_return(false)
      params = { export_type: "applications"}
      post :export, params: params
      response.status.should be_eql(302)
      flash[:notice].should be_eql(I18n.t('flash.general.access_denied'))
      response.should redirect_to Rails.application.routes.url_helpers.support_login_url(host: request.host)
    end

    it 'should not enqueue csv export job when user has insufficient workspace privilege' do
      allow_any_instance_of(Cmdb::ExportCiRoleValidation).to receive(:valid?).and_return(false)
      params = { export_type: "applications", filter: '[]'}
      post :export, params: params
      response.status.should be_eql(302)
      flash[:notice].should be_eql(I18n.t('flash.general.access_denied'))
      response.should redirect_to Rails.application.routes.url_helpers.support_login_url(host: request.host)
    end

    it 'should enqueue csv export job when request has valid workspace filter' do
      filter_param = [{ "condition" => "workspace_id", "operator" => "is_in", "value" => "2" }]
      allow_any_instance_of(Cmdb::ExportCiRoleValidation).to receive(:valid?).and_return(true)
      params = { export_type: "applications", filter: ActiveSupport::JSON.encode(filter_param)}
      post :export, params: params
      response_hash = JSON.parse(response.body)
      response_hash["success"].should be_eql(true)
    end

    context 'Push export event to central' do

      before do
        @test_app = create_cmdb_application(name: "test-#{Time.now.to_i}", status: Cmdb::Application::STATUS_CODES.key(:managed), managed_by_id: User.first.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        @test_asset = create_config_item(name: "installation_#{Time.now.to_i}", ci_type_id: @account.ci_types.laptop, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        @test_contract = create_contract(vendor_id: create_itil_vendor.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, license_type: Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:open_source] , application_id: @test_app.id, current_data_attributes: { license_count: 5})
        @test_app.application_users.create(user_id: User.first.id, contract_id: @test_contract.id) # creating app user
        @test_app.application_installations.create(config_item_id: @test_asset.id, installed_date: (Time.zone.now - rand(5).days))# creating app installation
        allow_any_instance_of(Cmdb::ExportCiRoleValidation).to receive(:valid?).and_return(true)
        allow_any_instance_of(Cmdb::ExportCiRoleValidation).to receive(:privileged_ws_ids).and_return([2])
      end

      after do
        @test_contract.destroy
        @test_app.destroy
        @test_asset.destroy
      end

      it 'should set export options for application data export and push the event to central' do
        last_data_export_count = DataExport.where(source: DataExport::EXPORT_TYPE[:application]).count
        expect_any_instance_of(DataExport).to receive(:push_to_central_v2)

        Sidekiq::Testing.inline! do
          params = { export_type: 'applications', filter: '[]'}
          post :export, params: params
        end

        response_hash = JSON.parse(response.body)
        response_hash["success"].should be_eql(true)
        expect(DataExport.where(source: DataExport::EXPORT_TYPE[:application]).count).to be_eql(last_data_export_count + 1)
        data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application]).last
        expect(data_export.options).not_to be_nil
        # TODO: test expected options
      end

      it 'should set export options for application user data export and push the event to central' do
        last_data_export_count = DataExport.where(source: DataExport::EXPORT_TYPE[:application_user]).count
        expect_any_instance_of(DataExport).to receive(:push_to_central_v2)

        Sidekiq::Testing.inline! do
          params = { export_type: 'application_users', application_id: "#{@test_app.id}"}
          post :export, params: params
        end

        response_hash = JSON.parse(response.body)
        response_hash["success"].should be_eql(true)
        expect(DataExport.where(source: DataExport::EXPORT_TYPE[:application_user]).count).to be_eql(last_data_export_count + 1)
        data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application_user]).last
        expect(data_export.options).not_to be_nil
        # TODO: test expected options
      end

      it 'should set export options for application installation data export and push the event to central' do
        last_data_export_count = DataExport.where(source: DataExport::EXPORT_TYPE[:application_installation]).count
        expect_any_instance_of(DataExport).to receive(:push_to_central_v2)

        Sidekiq::Testing.inline! do
          params = { export_type: 'application_installations', application_id: "#{@test_app.id}"}
          post :export, params: params
        end

        response_hash = JSON.parse(response.body)
        response_hash["success"].should be_eql(true)
        expect(DataExport.where(source: DataExport::EXPORT_TYPE[:application_installation]).count).to be_eql(last_data_export_count + 1)
        data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:application_installation]).last
        expect(data_export.options).not_to be_nil
        # TODO: test expected options
      end

      it 'should set export options for asset installation data export and push the event to central' do
        last_data_export_count = DataExport.where(source: DataExport::EXPORT_TYPE[:asset_installation]).count
        expect_any_instance_of(DataExport).to receive(:push_to_central_v2)

        Sidekiq::Testing.inline! do
          params = { export_type: 'asset_installations', asset_id: @test_asset.display_id}
          post :export, params: params
        end

        response_hash = JSON.parse(response.body)
        response_hash["success"].should be_eql(true)
        expect(DataExport.where(source: DataExport::EXPORT_TYPE[:asset_installation]).count).to be_eql(last_data_export_count + 1)
        data_export = DataExport.where(source: DataExport::EXPORT_TYPE[:asset_installation]).last
        expect(data_export.options).not_to be_nil
        # TODO: test expected options
      end

      it 'should not enqueue csv export job when asset is not found' do
        params = { export_type: 'asset_installations', asset_id: 12345}
        post :export, params: params
        response.should be_not_found
        expect(response.body).to match(/You may have mistyped the address or the page may have moved/)
      end

      it 'should not enqueue asset_installations csv export job when user has insufficient workspace privilege' do
        allow_any_instance_of(Cmdb::ExportCiRoleValidation).to receive(:valid?).and_return(false)
        params = { export_type: 'asset_installations', asset_id: @test_asset.display_id}
        post :export, params: params
        response.status.should be_eql(302)
        flash[:notice].should be_eql(I18n.t('flash.general.access_denied'))
        response.should redirect_to Rails.application.routes.url_helpers.support_login_url(host: request.host)
      end

      it 'should not enqueue csv export job when application is not found' do
        params = { export_type: 'application_installations', application_id: 100}
        post :export, params: params
        response.should be_not_found
        expect(response.body).to match(/You may have mistyped the address or the page may have moved/)
      end

      it 'should not enqueue application_installations csv export job when user has insufficient workspace privilege' do
        allow_any_instance_of(Cmdb::ExportCiRoleValidation).to receive(:valid?).and_return(false)
        params = { export_type: 'application_installations', application_id: "#{@test_app.id}"}
        post :export, params: params
        response.status.should be_eql(302)
        flash[:notice].should be_eql(I18n.t('flash.general.access_denied'))
        response.should redirect_to Rails.application.routes.url_helpers.support_login_url(host: request.host)
      end

      it 'should not enqueue application_users csv export job when user has insufficient workspace privilege' do
        allow_any_instance_of(Cmdb::ExportCiRoleValidation).to receive(:valid?).and_return(false)
        params = { export_type: 'application_users', application_id: "#{@test_app.id}"}
        post :export, params: params
        response.status.should be_eql(302)
        flash[:notice].should be_eql(I18n.t('flash.general.access_denied'))
        response.should redirect_to Rails.application.routes.url_helpers.support_login_url(host: request.host)
      end

    end

  end
end
