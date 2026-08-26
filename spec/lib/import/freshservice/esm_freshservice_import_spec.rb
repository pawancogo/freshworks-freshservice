# frozen_string_literal: true
require 'spec_helper'
require 'sidekiq/testing'

describe Import::Freshservice::EsmFreshserviceImport, type: :service do
  include TicketHelper
  include WorkspaceHelper
  include FreshserviceImportHelper

  setup :activate_authlogic

  before_all do
    @account = Account.fetch_by_id(@account.id).make_current

    @primary_workspace = @account.workspaces.create({ name: 'Test-IT', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], display_id: Workspace.primary_workspace_display_id, template_type: Workspace::TEMPLATE_TYPE[:it], primary: 1 }).make_current
    @user = create_admin_user(@account)
    @base_dir =  Dir.mktmpdir
  end

  after(:all) do
    FileUtils.remove_dir(@base_dir, true)
  end

  context 'Enqueue workers to import freshservice to freshservice - ESM' do
    it 'should enqueue local workspaces worker and import global workspace data' do
      test_instance = Import::Freshservice::EsmFreshserviceImport.new
      Admin::DataImport.where(account_id: @account.id, source: Admin::DataImport::IMPORT_TYPE[:freshservice])&.destroy_all
      %w[Global IT Test].each { |ws| FileUtils.mkdir_p "#{@base_dir}/#{ws}" }
      allow(test_instance).to receive(:esm_extract_zip).and_return({base_dir: "#{@base_dir}/Global", workspaces: %w[Global IT Test]})
      test_instance.perform({account_id: @account.id, admin_user_id: @user.id, freshservice: {}, domain: 'test@freshservice.com'})
    end

    it 'should raise error when global ws is not present' do

      import_record = Admin::DataImport.create({status: Admin::DataImport::ZEN_IMPORT_STATUS[:started], source: Admin::DataImport::IMPORT_TYPE[:freshservice], account_id: @account.id})
      test_instance = Import::Freshservice::EsmFreshserviceImport.new
      FileUtils.remove_dir(@base_dir, true) if !File.exist?(@base_dir)
      allow(test_instance).to receive(:esm_extract_zip).and_return({base_dir: '', workspaces: %w[Global IT Test]})
      test_instance.perform({account_id: @account.id, admin_user_id: @user.id, freshservice: {}, domain: 'test@freshservice.com'})
    ensure
      import_record&.destroy!
    end

    it 'should raise error if global ws is not completed' do
      import_record = Admin::DataImport.create({status: Admin::DataImport::ZEN_IMPORT_STATUS[:started], source: Admin::DataImport::IMPORT_TYPE[:freshservice], account_id: @account.id})
      test_instance = Import::Freshservice::EsmFreshserviceImport.new
      FileUtils.mkdir_p @base_dir if !File.exist?(@base_dir)
      %w[Global IT Test].each { |ws| FileUtils.mkdir_p "#{@base_dir}/#{ws}" }
      allow_any_instance_of(Import::Freshdesk::FdFsCommonMigrations).to receive(:run_import).and_return(false)
      allow(test_instance).to receive(:esm_extract_zip).and_return({base_dir: "#{@base_dir}/Global", workspaces: %w[Global IT Test]})
      test_instance.perform({account_id: @account.id, admin_user_id: @user.id, freshservice: {}, domain: 'test@freshservice.com'})
    ensure
      import_record&.destroy!
    end

    it 'should enqueue attachments worker' do
      test_instance = Object.new.extend(Import::Freshservice::Change)
      allow(test_instance).to receive(:import_status_hash).and_return('')
      test_instance.instance_variable_set(:@current_account, @account)
      test_instance.instance_variable_set(:@current_context, @primary_workspace)
      test_instance.safe_send(:save_attachments, '', nil , 'ticket', nil)

      test_instance.safe_send(:save_attachments, '', nil , 'ticket', nil)
    end
  end

  context 'ESM Freshservice Import' do
    before_all do
      @esm_params = {account_id: @account.id, admin_user_id: @user.id, freshservice: {}, domain: 'test@freshservice.com', workspace_name: @primary_workspace.name}
      @agent.import_id = @agent.id
      @agent.save
    end
    before(:each) do
      login_admin
      FileUtils.mkdir_p @base_dir unless File.exist?(@base_dir)
      allow_any_instance_of(Import::Freshdesk::FdFsCommonMigrations).to receive(:run_import).and_return(true)
    end

    it 'should import esm releases' do
      expected_releases_count = @primary_workspace.releases.count + 2
      release_xml = get_esm_itil_xml('release', @primary_workspace.display_id, @agent.id)
      File.open(File.join(@base_dir, 'Releases.xml'), 'w+') { |f| f.write(release_xml) }
      test_instance = Import::Freshservice::Start.new(@esm_params)
      allow(test_instance).to receive(:get_custom_hash).and_return(nil)
      allow(test_instance).to receive(:esm_extract_zip).and_return({base_dir: @base_dir, workspaces: nil})
      test_instance.perform
      @primary_workspace.releases.count.should be_eql(expected_releases_count)
    ensure
      FileUtils.rm_f(File.join(@base_dir, 'Releases.xml'))
    end

    it 'should import esm changes' do
      expected_changes_count = @primary_workspace.itil_changes.count + 2
      change_xml = get_esm_itil_xml('change', @primary_workspace.display_id, @agent.id)
      File.open(File.join(@base_dir, 'Changes.xml'), 'w+') { |f| f.write(change_xml) }
      test_instance = Import::Freshservice::Start.new({account_id: @account.id, admin_user_id: @user.id, freshservice: {}, domain: 'test@freshservice.com'})
      allow(test_instance).to receive(:get_custom_hash).and_return(nil)
      allow(test_instance).to receive(:extract_zip).and_return(@base_dir)
      test_instance.perform
      @primary_workspace.itil_changes.count.should be_eql(expected_changes_count)
    ensure
      FileUtils.rm_f(File.join(@base_dir, 'Changes.xml'))
    end

    it 'should import esm problems' do
      expected_problems_count = @primary_workspace.problems.count + 2
      problem_xml = get_esm_itil_xml('problem', @primary_workspace.display_id, @agent.id)
      File.open(File.join(@base_dir, 'Problems.xml'), 'w+') { |f| f.write(problem_xml) }
      test_instance = Import::Freshservice::Start.new(@esm_params)
      allow(test_instance).to receive(:get_custom_hash).and_return(nil)
      allow(test_instance).to receive(:esm_extract_zip).and_return({base_dir: @base_dir, workspaces: nil})
      test_instance.perform
      @primary_workspace.problems.count.should be_eql(expected_problems_count)
    ensure
      FileUtils.rm_f(File.join(@base_dir, 'Problems.xml'))
    end
  end
end
