# frozen_string_literal: true
require 'spec_helper'

describe Helpdesk::CompleteExport do
  include WorkspaceHelper
  include GroupHelper
  include Export::Util
  include HashUtil
  include SecurityNotification

  setup :activate_authlogic

  before(:each) do
    @account = Account.current
    @account.reload.make_current
    @account.reload.data_exports.destroy_all
    login_admin
    @current_user = User.current
    @global_ws = create_workspaces({template_type: Workspace::TEMPLATE_TYPE[:global], display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})
    @primary_ws = @account.workspaces&.primary_workspace || create_workspaces({primary: true, display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID})
    @primary_ws.make_current
  end

  it 'should handle exception and send mail during export in production' do
    allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(false)
    allow_any_instance_of(Account).to receive(:archived_ticket_export?).and_return(false)
    @current_account = @account.reload.make_current
    allow(Account).to receive(:current).and_return(@current_account)
    @data_export = current_account.data_exports.new(user_id: @current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    @data_export.save

    args = {
      email: @current_user.email,
      entity_type: 'tickets',
      workspace_id: @primary_ws.display_id
    }

    allow_any_instance_of(Mail::Message).to receive(:deliver_custom).and_return(true)
    allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_custom).and_return(true)

    allow_any_instance_of(Helpdesk::CompleteExport).to receive(:set_current_user).and_raise(StandardError.new('Test exception'))
    allow(Rails).to receive(:env) { 'production'.inquiry }

    Helpdesk::CompleteExport.new(args).perform_export_completion
    expect(@data_export.reload.terminated?).to be true
  end

  it 'should handle exception and should not send mail during export in staging' do
    allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(false)
    allow_any_instance_of(Account).to receive(:archived_ticket_export?).and_return(false)
    @current_account = @account.reload.make_current
    allow(Account).to receive(:current).and_return(@current_account)
    @data_export = current_account.data_exports.new(user_id: @current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    @data_export.save

    args = {
      email: @current_user.email,
      entity_type: 'tickets',
      workspace_id: @primary_ws.display_id
    }

    allow_any_instance_of(Mail::Message).to receive(:deliver_custom).and_return(true)
    allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_custom).and_return(true)

    allow_any_instance_of(Helpdesk::CompleteExport).to receive(:set_current_user).and_raise(StandardError.new('Test exception'))
    allow(Rails).to receive(:env) { 'staging'.inquiry }

    Helpdesk::CompleteExport.new(args).perform_export_completion
    expect(@data_export.reload.terminated?).to be true
  end

  it 'should perform export completion' do
    @current_account = @account.reload.make_current
    current_user.make_current
    email = current_user.email
    @data_export = current_account.data_exports.new(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    @data_export.save
    entity_type = 'tickets'

    args = {
      email: email,
      entity_type: entity_type,
      workspace_id: @primary_ws.display_id
    }
    update_ticket_batch_status(0, DataExport::EXPORT_STATUS[:completed])
    Helpdesk::CompleteExport.new(args).perform_export_completion
    expect(BaseRedis::SpamWatcher.get_full_hash(file_key)).to eql({})
    expect(BaseRedis::SpamWatcher.get_full_hash(account_tickets_key)).to eql({})
    expect(BaseRedis::SpamWatcher.get_full_hash(account_users_key)).to eql({})
  end

  it 'should start perform archived export after account export complete' do
    allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
    allow_any_instance_of(Account).to receive(:archived_ticket_export?).and_return(true)
    @current_account = @account.reload.make_current
    current_user.make_current
    email = current_user.email
    @archived_data_export = current_account.data_exports.new(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:archived_backup])
    @archived_data_export.save
    @data_export = current_account.data_exports.new(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    @data_export.save
    entity_type = 'archived_tickets'

    args = {
      email: email,
      entity_type: entity_type,
      workspace_id: @primary_ws.display_id
    }
    update_ticket_batch_status(0, DataExport::EXPORT_STATUS[:completed])
    Helpdesk::CompleteExport.new(args).perform_export_completion
  end

  it 'should download all files from s3 folder to local' do
    allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(false)
    allow_any_instance_of(Account).to receive(:archived_ticket_export?).and_return(false)
    @current_account = @account.reload.make_current
    allow(Account).to receive(:current).and_return(@current_account)
    @data_export = current_account.data_exports.new(user_id: @current_user.try(:id), source: DataExport::EXPORT_TYPE[:backup])
    @data_export.save

    args = {
      email: @current_user.email,
      entity_type: 'tickets',
      workspace_id: @primary_ws.display_id
    }

    # removing output directory
    tmp_out_dir = "#{Rails.root}/tmp/#{@current_account.id}/#{@primary_ws.name}"
    FileUtils.rm_rf(tmp_out_dir)

    # storing temp file in S3
    s3_path = "#{@current_account.id}/#{@primary_ws.name}/solution.csv"
    file = fixture_file_upload('imports/solution.csv', 'csv')
    CloudAdapter::Storage.store(s3_path, file, S3_CONFIG[:bucket])
    obj = CloudAdapter::Storage.get_object(s3_path, S3_CONFIG[:bucket])
    allow_any_instance_of(CloudAdapter::Storage).to receive(:find_with_prefix).and_return([obj])

    Helpdesk::CompleteExport.new(args).perform_export_completion

    allow_any_instance_of(CloudAdapter::Storage).to receive(:find_with_prefix).and_raise(StandardError)
    Helpdesk::CompleteExport.new(args).perform_export_completion
    expect(BaseRedis::SpamWatcher.get_full_hash(file_key)).to eql({})
    expect(BaseRedis::SpamWatcher.get_full_hash(account_tickets_key)).to eql({})
    expect(BaseRedis::SpamWatcher.get_full_hash(account_users_key)).to eql({})
  end
end
