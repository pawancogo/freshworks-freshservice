# frozen_string_literal: true
require 'spec_helper'

describe Helpdesk::ExportDataWorker do
  include WorkspaceHelper
  include Export::Util

  setup :activate_authlogic

  before do
    @account.make_current
    @account.reload
    login_admin unless current_user
  end

  before_all do
    @account = Account.fetch_by_id(@account.id).make_current
    @account.data_exports.destroy_all
    @account.reload
    @account.make_current
  end

  after(:all) do
    @account = Account.current || Account.first.make_current
    @account.clear_workspaces_from_cache
  end

  it 'should terminate data export when crossed termination period' do
    @account = Account.find(@account.id).make_current
    @account.data_exports.destroy_all
    @account.reload
    @data_export = current_account.data_exports.new(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    @data_export.save
    enqueue_param = {
      'termination_period' => 0,
      'enqueued_at' => 1.month.ago.to_i,
      'args' => [
        {
          data_export_id: @data_export.id
        }
      ]
    }
    expect { |b| Middleware::Sidekiq::Server::LimitRestart.new.call(Export::BatchExportData.new, enqueue_param, :data_batch_export, &b) }.to raise_exception
    enqueue_param['args'].first[:data_export_id] = -1 # to handle export absence case
    expect { |b| Middleware::Sidekiq::Server::LimitRestart.new.call(Export::BatchExportData.new, enqueue_param, :data_batch_export, &b) }.to raise_exception
  end

  # it 'should start data export for all the ws' do
  #   @account = Account.fetch_by_id(@account.id).make_current
  #
  #
  #   @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
  #   @primary_ws = Workspace.primary_workspace
  #   @account.clear_workspaces_from_cache
  #
  #   allow_any_instance_of(Helpdesk::ExportBatchDataWorker).to receive(:completed_ws_batches?).and_return(true)
  #   @data_export = current_account.data_exports.new(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
  #   @data_export.save
  #   Account.current.workspaces.each do |workspace|
  #     enqueue_param = { workspace_id: workspace.display_id, domain: current_account.full_domain, email: current_user.email }
  #     Helpdesk::ExportDataWorker.new(enqueue_param).perform
  #   end
  #   xml_data = CloudAdapter::Storage.read("#{@account.id}/#{@global_ws.name}/Users1_0.xml", S3_CONFIG[:bucket], {region: PodConfig['GLOBAL_REGION']})
  #   json_resp = Hash.from_trusted_xml(xml_data)['users']
  #   expect(json_resp).to_not be nil
  # end

  it 'esm case to export workspace data' do
    @account = Account.fetch_by_id(@account.id).make_current
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @account.clear_workspaces_from_cache
    allow_any_instance_of(Helpdesk::ExportBatchDataWorker).to receive(:completed_ws_batches?).and_return(true)
    @data_export = current_account.data_exports.new(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    @data_export.save
    enqueue_param = { workspace_id: @global_ws.display_id, domain: current_account.full_domain, email: current_user.email }
    Helpdesk::ExportDataWorker.new(enqueue_param).perform
  end

  it "should attachment be set AttachmentUrlExtension" do
    @account = Account.find(@account.id).make_current
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @data_export = current_account.data_exports.new(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    @data_export.save
    Account.current.enable_extended_attachment_expiry!
    enqueue_param = { domain: current_account.full_domain, email: current_user.email, workspace_id: @global_ws.display_id }
    Helpdesk::ExportDataWorker.new(enqueue_param).perform
    expect(Current::AttachmentUrlExtension.url_extension_enabled?).to eq true
    Account.find(@account.id).clear_extended_attachment_expiry! # Since current acc will be reset
  end

  it 'should skip the modules if already completed' do
    @account = Account.fetch_by_id(@account.id).make_current
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
    @data_export = current_account.data_exports.new(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    @data_export.save
    export_modules = %w(solutions departments workspace)
    export_modules.each { |mod| update_export_count(mod) }
    enqueue_param = { domain: current_account.full_domain, email: current_user.email, workspace_id: @global_ws.display_id }
    Helpdesk::ExportDataWorker.new(enqueue_param).perform
  end

  it 'should skip the already enqueued batch during single batch exports' do
    @account = Account.fetch_by_id(@account.id).make_current
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
    @data_export = current_account.data_exports.create(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    entity = 'users'
    batch_no = 1 # single batch
    enqueue_param = { domain: current_account.full_domain, email: current_user.email, workspace_id: @global_ws.display_id }
    allow_any_instance_of(Account).to receive(:features_included?).and_return(true) # to include config items, PCR
    test_instance = Helpdesk::ExportDataWorker.new(enqueue_param)
    allow(test_instance).to receive(:batch_enqueued?).with(entity, batch_no).and_return(true)
    allow(test_instance).to receive(:"#{entity}_count").and_return(DataExport::EXPORT_DATA_SPLIT_LIMIT / 2)
    export_modules = %w(solutions departments workspace)
    export_modules.each { |mod| update_export_count(mod) } # marking other global modules as completed to check users alone
    test_instance.perform
  end

  it 'should skip the already enqueued batch during multiple batch exports' do
    @account = Account.fetch_by_id(@account.id).make_current
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
    @data_export = current_account.data_exports.create(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    entity = 'users'
    batch_no = 2 # multiple batches
    allow_any_instance_of(Account).to receive(:features_included?).and_return(true) # to include config items, PCR
    enqueue_param = { domain: current_account.full_domain, email: current_user.email, workspace_id: @global_ws.display_id }
    test_instance = Helpdesk::ExportDataWorker.new(enqueue_param)
    batch_no.times.each { |i| allow(test_instance).to receive(:batch_enqueued?).with(entity, i + 1).and_return(true) }
    allow(test_instance).to receive(:users_count).and_return(DataExport::EXPORT_DATA_SPLIT_LIMIT * 2)
    export_modules = %w(solutions departments workspace)
    export_modules.each { |mod| update_export_count(mod) } # marking other global modules as completed to check users alone
    test_instance.perform
  end

  it 'should include feature specific modules for local workspace if feature included' do
    @account = Account.fetch_by_id(@account.id).make_current
    @primary_workspace = Workspace.primary_workspace.make_current
    @data_export = current_account.data_exports.create(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(true) # to include config items
    allow_any_instance_of(Account).to receive(:features_included?).with(:itil_modules).and_return(true) # to include PCR
    allow_any_instance_of(Account).to receive(:features_included?).with(:msp_plugin).and_return(true) # to enable msp
    enqueue_param = { domain: current_account.full_domain, email: current_user.email, workspace_id: @primary_workspace.display_id }
    test_instance = Helpdesk::ExportDataWorker.new(enqueue_param)
    test_instance.perform
  end

  it 'should not include feature specific modules for local workspace if feature not included' do
    @account = Account.fetch_by_id(@account.id).make_current
    @primary_workspace = Workspace.primary_workspace.make_current
    @data_export = current_account.data_exports.create(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(false) # to exclude config items
    allow_any_instance_of(Account).to receive(:features_included?).with(:itil_modules).and_return(false) # to exclude PCR
    allow_any_instance_of(Account).to receive(:features_included?).with(:msp_plugin).and_return(false) # to disable msp
    enqueue_param = { domain: current_account.full_domain, email: current_user.email, workspace_id: @primary_workspace.display_id }
    test_instance = Helpdesk::ExportDataWorker.new(enqueue_param)
    test_instance.perform
  end
end
