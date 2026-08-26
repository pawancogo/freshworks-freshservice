# frozen_string_literal: true
require 'spec_helper'

describe Import::Zen::ZenStatusWorker do
  include WorkspaceHelper
  include Import::CommonFunctions

  setup :activate_authlogic

  before_all do
    @account = Account.fetch_by_id(@account.id).make_current
    @admin_user = create_admin_user(@account)
  end

  before(:each) do
    login_admin
  end

  context 'Freshservice Import Status Worker Case' do
    before_all do
      @primary_workspace = @account.workspaces.find_by(primary: true).make_current
      @esm_params = { account_id: @account.id , source: 'freshservice', current_user_id: @admin_user.id, workspace_ids: @account.workspaces.collect(&:display_id).compact}
    end

    before(:each) do
      Admin::DataImport.where(account_id: @account.id, source: Admin::DataImport::IMPORT_TYPE[:freshservice])&.destroy_all
      @import_record = Admin::DataImport.create({status: Admin::DataImport::ZEN_IMPORT_STATUS[:started], source: Admin::DataImport::IMPORT_TYPE[:freshservice], account_id: @account.id})
      @import_record.attachments.create(content_file_name: 'testing', content_content_type: 'txt', description: '#{@source} data', skip_file_type_validation: true)
    end

    after(:each) do
      clear_import_queues
      Thread.current["zenimport_#{@account.id}"] = nil if @account
      RequestStore.store[:import_id] = nil
    end

    it 'should check for workspace import completion' do
      clear_import_queues
      FileUtils.mkdir_p "/tmp/import/files/extract/testing"
      BaseRedis::SpamWatcher.add_to_hash(import_status_hash('freshservice'), 'nodes', %w[ticket problems changes releases group solution].to_json)
      BaseRedis::SpamWatcher.add_to_hash(import_status_hash('freshservice', Workspace::GLOBAL_WORKSPACE_DISPLAY_ID), 'nodes', %w[ticket problems changes releases group solution].to_json)
      test_instance = Import::Zen::ZenStatusWorker.new(@esm_params)
      allow(test_instance).to receive(:export_import_logs).and_return('')
      allow(test_instance).to receive(:completed?).and_return(true)
      test_instance.perform
      expect(test_instance.safe_send(:ws_import_completed?, @account.id)).to be_eql(true)
    end

    it 'should check for workspace import not completed' do
      BaseRedis::SpamWatcher.add_to_hash(import_status_hash('freshservice'), 'nodes', %w[ticket problems changes releases group solution].to_json)
      BaseRedis::SpamWatcher.add_to_hash(import_status_hash('freshservice'), 'group', Admin::DataImport::ZEN_IMPORT_STATUS[:started])
      BaseRedis::SpamWatcher.add_to_hash(import_status_hash('freshservice', Workspace::GLOBAL_WORKSPACE_DISPLAY_ID), 'nodes', %w[ticket problems changes releases group solution].to_json)
      test_instance = Import::Zen::ZenStatusWorker.new(@esm_params)
      allow(test_instance).to receive(:export_import_logs).and_return('')
      test_instance.perform
      expect(test_instance.safe_send(:ws_import_completed?, @account.id)).to be_falsey
    end

    it 'should have already deleted import record due to error' do
      Admin::DataImport.where(account_id: @account.id, source: Admin::DataImport::IMPORT_TYPE[:freshservice])&.destroy_all
      BaseRedis::SpamWatcher.add_to_hash(import_status_hash('freshservice'), 'nodes', %w[ticket problems changes releases group solution].to_json)
      BaseRedis::SpamWatcher.add_to_hash(import_status_hash('freshservice'), "import_attachment_expired", 'HTTP 403 Error')
      test_instance = Import::Zen::ZenStatusWorker.new(@esm_params)
      allow(test_instance).to receive(:export_import_logs).and_return('')
      test_instance.perform
      test_instance = Import::Zen::ZenStatusWorker.new
      expect(test_instance.safe_send(:esm_freshservice_import?)).to be_falsey
    end

    it 'should check for csv import' do
      Admin::DataImport.where(account_id: @account.id, source: Admin::DataImport::IMPORT_TYPE[:csv])&.destroy_all
      import_record = Admin::DataImport.create({status: Admin::DataImport::ZEN_IMPORT_STATUS[:started], source: Admin::DataImport::IMPORT_TYPE[:csv], account_id: @account.id})
      test_instance = Import::Zen::ZenStatusWorker.new({ account_id: @account.id , source: 'csv', current_user_id: @admin_user.id})
      allow(test_instance).to receive(:export_import_logs).and_return('')
      test_instance.perform
      allow(test_instance).to receive(:queue_size).and_return(10)
      test_instance.perform
      expect(test_instance.safe_send(:esm_freshservice_import?)).to be_falsey
    ensure
      import_record&.destroy
    end

    it 'should process taguse update on csv import' do
      Admin::DataImport.where(account_id: @account.id, source: Admin::DataImport::IMPORT_TYPE[:csv])&.destroy_all
      Admin::DataImport.create({status: Admin::DataImport::ZEN_IMPORT_STATUS[:started], source: Admin::DataImport::IMPORT_TYPE[:csv], account_id: @account.id})
      test_instance = Import::Zen::ZenStatusWorker.new({ account_id: @account.id , source: 'csv', current_user_id: @admin_user.id})
      allow(test_instance).to receive(:export_import_logs).and_return('')
      allow(BaseRedis).to receive(:smembers).with(Redis::RedisKeys.key(:import_ticket_tags, @account.id)).and_return(%w(csv_import_tag1 csv_import_tag2))
      allow(BaseRedis).to receive(:smembers).with(Redis::RedisKeys::BG_SHORYUKEN_QUEUES).and_return([])
      test_instance.perform
    end

    it 'should raise exception while processing taguse update on invalid value' do
      Admin::DataImport.where(account_id: @account.id, source: Admin::DataImport::IMPORT_TYPE[:csv])&.destroy_all
      Admin::DataImport.create({status: Admin::DataImport::ZEN_IMPORT_STATUS[:started], source: Admin::DataImport::IMPORT_TYPE[:csv], account_id: @account.id})
      test_instance = Import::Zen::ZenStatusWorker.new({ account_id: @account.id , source: 'csv', current_user_id: @admin_user.id})
      allow(test_instance).to receive(:export_import_logs).and_return('')
      allow(BaseRedis).to receive(:smembers).with(Redis::RedisKeys.key(:import_ticket_tags, @account.id)).and_return('csv_import_tag1')
      allow(BaseRedis).to receive(:smembers).with(Redis::RedisKeys::BG_SHORYUKEN_QUEUES).and_return([])
      test_instance.perform
    end
  end
end
