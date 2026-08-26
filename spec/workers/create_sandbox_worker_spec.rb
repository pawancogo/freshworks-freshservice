# frozen_string_literal: false

require 'spec_helper'

describe Sandbox::CreateSandboxWorker do
  include TicketHelper
  include SandboxHelper
  include WorkflowsHelper
  include Catalog::ItemHelper
  include StateFlowHelper
  include Sandbox::HelperMethods

  setup :activate_authlogic

  before_all do
    Thread.current[:sandbox_rspec] = true
    ActsAsTenant.current_tenant = @account
    @account.features.sandbox.create
    @account.features.sandbox_display.create
    @account.clear_sandbox_v2!
    @account.change_fields.destroy_all

    @account.make_current
    current_path = Dir.pwd
    path = get_sb_repo_path
    unless dir_exist?(path)
      create_directory(path)
      Dir.chdir path
      system('git init')
      Dir.chdir current_path
    end
    field_options
  end

  before(:each) do
    @account.reload
    log_in(@agent)
  end

  it { is_expected.to be_retryable 0 }

  it { is_expected.to be_processed_in :legacy_sandbox }

  describe 'ESM Sandbox Process' do
    before_all do
      @account.make_current

      @global_ws = Workspace.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
      @primary_ws = Workspace.find_by(primary: true)
    end

    before(:each) do
      @account.make_current
      Thread.current[:sandbox_rspec] = true
    end

    after(:each) do
      @account.make_current
      Thread.current[:sandbox_rspec] = false
    end

    after(:all) do
      @account.make_current
    end

    it 'should create sandbox - ESM' do
      @workspace = @primary_ws
      @sb_acc_available = false

      allow_any_instance_of(Account).to receive(:global_workspace_from_cache).and_return(@global_ws)
      allow_any_instance_of(User).to receive(:privileged_workspaces_cache).and_return([@global_ws.display_id, @primary_ws.display_id])
      allow_any_instance_of(Solution::Folder).to receive(:set_workspace_id).and_return(nil)
      allow_any_instance_of(Itil::Department).to receive(:custom_field_aliases).and_return(nil)
      skip_features = Sandbox::Constants::FEATURES_TO_SKIP
      skip_features.each do |feature|
        @account.features.send(feature.gsub('Feature', '').underscore).create
      end
      ::Config.clear_cache_for(:sandbox_config)
      sandbox_config = @account.configs.where(config_type: 3).first
      ws_sb_available = sandbox_config.present? ? sandbox_config.config.dig(:sandbox, :workspace_info, @primary_ws.try(:display_id)) : nil
      if sandbox_config.present? && ws_sb_available.present?
        sandbox_account_id = sandbox_config.config[:sandbox][:id]
        Sharding.select_shard_of(sandbox_account_id) do
          Integrations::Application.create({name: 'jira', display_name: 'integrations.jira.label', description: 'integrations.jira.desc'})
        end
        create_sandbox_job(@account.id, sandbox_account_id, SandboxJob::JOB_TYPES[:destroy_sandbox], @primary_ws.display_id)
        user = @account.users.first
        Sandbox::DestroyWorker.new.perform({account_id: @account.id, sandbox_account_id: sandbox_account_id, current_user_email: user.email, create_tag: false, workspace_id: @primary_ws.id, single_workspace_destroy: false})
      end
      table_order = Sandbox::TableInfo::TABLE_ORDER
      modified_table_order = table_order.deep_dup
      modified_table_order.delete('ServiceForm')
      Sandbox::TableInfo::TABLE_ORDER = modified_table_order
      create_sandbox
      @account.make_current
      Sandbox::TableInfo::TABLE_ORDER = table_order
      create_sandbox_job = SandboxJob.where(job_type: SandboxJob::JOB_TYPES[:account_creation], account_id: @account.id, workspace_id: @primary_ws.display_id).last
      expect(create_sandbox_job).not_to be_nil
    end

    it 'should create sandbox - ESM - 2nd workspace' do
      @workspace = @global_ws
      @sb_acc_available = true

      allow_any_instance_of(Account).to receive(:global_workspace_from_cache).and_return(@global_ws)
      allow_any_instance_of(User).to receive(:privileged_workspaces_cache).and_return([@global_ws.display_id, @primary_ws.display_id])
      allow_any_instance_of(Solution::Folder).to receive(:set_workspace_id).and_return(nil)
      allow_any_instance_of(Itil::Department).to receive(:custom_field_aliases).and_return(nil)
      skip_features = Sandbox::Constants::FEATURES_TO_SKIP
      skip_features.each do |feature|
        @account.features.send(feature.gsub('Feature', '').underscore).create
      end
      ::Config.clear_cache_for(:sandbox_config)
      allow_any_instance_of(Account).to receive(:sandbox_account_id).and_return(@account.id)
      table_order = Sandbox::TableInfo::TABLE_ORDER
      modified_table_order = table_order.deep_dup
      modified_table_order.delete('ServiceForm')
      Sandbox::TableInfo::TABLE_ORDER = modified_table_order
      create_sandbox
      @account.make_current
      create_sandbox_job = SandboxJob.where(job_type: SandboxJob::JOB_TYPES[:account_creation], sandbox_account_id: @account.id, account_id: @account.id, workspace_id: @global_ws.display_id).last
      expect(create_sandbox_job).not_to be_nil
    end

  end

  describe 'V2 Sandbox Process' do
    before_all do
      @account.make_current
      @account.enable_sandbox_v2!

    end

    before(:each) do
      @account.make_current
      Thread.current[:sandbox_rspec] = true
    end

    after(:each) do
      @account.make_current
      Thread.current[:sandbox_rspec] = false
    end

    after(:all) do
      @account.make_current
      @account.clear_sandbox_v2!
    end

    it 'should create sandbox' do
      @sb_acc_available = false
      allow_any_instance_of(Account).to receive(:sandbox_v2?).and_return(true)
      allow_any_instance_of(Solution::Folder).to receive(:set_workspace_id).and_return(nil)
      allow_any_instance_of(Itil::Department).to receive(:custom_field_aliases).and_return(nil)
      skip_features = Sandbox::Constants::FEATURES_TO_SKIP
      skip_features.each do |feature|
        @account.features.send(feature.gsub('Feature', '').underscore).create
      end
      ::Config.clear_cache_for(:sandbox_config)
      sandbox_config = @account.configs.where(config_type: 3).first
      if sandbox_config.present?
        sandbox_account_id = sandbox_config.config[:sandbox][:id]
        Sharding.select_shard_of(sandbox_account_id) do
          Integrations::Application.create({name: 'jira', display_name: 'integrations.jira.label', description: 'integrations.jira.desc'})
        end
        create_sandbox_job(@account.id, sandbox_account_id, SandboxJob::JOB_TYPES[:destroy_sandbox])
        user = @account.users.first
        Sandbox::DestroyWorker.new.perform({account_id: @account.id, sandbox_account_id: sandbox_account_id, current_user_email: user.email, create_tag: false})
      end
      table_order = Sandbox::TableInfo::TABLE_ORDER
      modified_table_order = table_order.deep_dup
      modified_table_order.delete('ServiceForm')
      Sandbox::TableInfo::TABLE_ORDER = modified_table_order
      create_sandbox
      @account.make_current
      create_sandbox_job = SandboxJob.where(job_type: SandboxJob::JOB_TYPES[:account_creation], account_id: @account.id).last
      expect(create_sandbox_job).not_to be_nil
    end

    it 'should sandbox destroy' do
      allow_any_instance_of(Account).to receive(:sandbox_v2?).and_return(true)
      allow_any_instance_of(Account).to receive(:v2_sandbox?).and_return(true)
      ::Config.clear_cache_for(:sandbox_config)
      @account.make_current
      allow_any_instance_of(Account).to receive(:sandbox_account_id).and_return(@account.id)
      allow_any_instance_of(Account).to receive(:collect_properties_v2).and_return({})
      allow_any_instance_of(Catalog::Item).to receive(:include_fields).and_return(true)
      allow_any_instance_of(Catalog::Item).to receive(:prepare_form_json).and_return({})
      allow_any_instance_of(Catalog::Item).to receive(:fserv_form_delete).and_return(true)
      Sandbox::DestroyWorker.clear
      allow_any_instance_of(Integrations::Application).to receive(:find_by).and_return(@account)
      user = @account.users.first
      create_sandbox_job(@account.id, @account_id, SandboxJob::JOB_TYPES[:destroy_sandbox])
      Sandbox::DestroyWorker.new.perform({account_id: @account.id, sandbox_account_id: @account.id, current_user_email: user.email, create_tag: false})
      destroy_sandbox_job = SandboxJob.where(job_type: SandboxJob::JOB_TYPES[:destroy_sandbox], sandbox_account_id: @account.id, account_id: @account.id).last
      expect(destroy_sandbox_job).to be_nil
      sandbox_account_domain = "#{@account.domain}-fs-sandbox.#{@account.full_domain.split('.')[1..-1].join(".")}"
      sandbox_account = Account.find_by(full_domain: sandbox_account_domain)
      expect(sandbox_account).to be_nil
    end
  end

  describe 'Sandbox Process' do

    before_all do
      @account.clear_sandbox_v2!
    end

    before(:each) do
      Thread.current[:sandbox_rspec] = true
    end

    after(:each) do
      Thread.current[:sandbox_rspec] = false
    end

    after(:all) do
      @account.clear_sandbox_v2!
    end

    context '#post_data_migration_activities' do

      context 'when account is cloned' do
      end

      it 'should enable support v2 and portal_designer if prod account support v2 and portal_designer enabled' do
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
        allow_any_instance_of(Account).to receive(:portal_designer?).and_return(true)
        test_object = Object.new.extend(Sandbox::PostMigrationHelper)
        test_object.safe_send(:post_data_migration_activities, {prod_account_id: @account.id})
        production_account_flags = test_object.safe_send(:production_account_flags, @account.id)
        expect(production_account_flags[:support_v2]).to eq(true)
        expect(production_account_flags[:portal_designer]).to eq(true)
      end

      it 'should disable portal_designer if prod account portal_designer is disabled' do
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
        allow_any_instance_of(Account).to receive(:portal_designer?).and_return(false)
        test_object = Object.new.extend(Sandbox::PostMigrationHelper)
        test_object.safe_send(:post_data_migration_activities, {prod_account_id: @account.id})
        production_account_flags = test_object.safe_send(:production_account_flags, @account.id)
        expect(production_account_flags[:support_v2]).to eq(true)
        expect(production_account_flags[:portal_designer]).to eq(false)
      end

      it 'should disable support v2 if prod account support v2 is disabled' do
        allow_any_instance_of(Account).to receive(:support_v2?).and_return(false)
        test_object = Object.new.extend(Sandbox::PostMigrationHelper)
        test_object.safe_send(:post_data_migration_activities, {prod_account_id: @account.id})
        production_account_flags = test_object.safe_send(:production_account_flags, @account.id)
        expect(production_account_flags[:support_v2]).to eq(false)
      end
    end

    # https://github.com/freshdesk/itildesk/pull/14623
    # Code coverage as part of cleanup
    it 'should call transform api lookup' do
      test_object = Object.new.extend(Sandbox::PostMigrationHelper)
      test_object.safe_send(:transform_api_lookup_config, {}, {})
    end

  end

  def field_options
    %w[priority impact risk].each do |field_name|
      field = @account.change_fields.where(name: "#{field_name}")
      field.each do|f|
        options = f.field_options
        options[:choices] = case(field_name.to_sym)
                              when :priority
                                [{value: 'Low', option_id: 1}, {value: 'Medium', option_id: 2}, {value: 'High', option_id: 3}, {value: 'Urgent', option_id: 4}]
                              when :impact
                                [{value: 'Low', option_id: 1}, {value: 'Medium', option_id: 2}, {value: 'High', option_id: 3}]
                              when :risk
                                [{value: 'Low', option_id: 1}, {value: 'Medium', option_id: 2}, {value: 'High', option_id: 3}, {value: 'Very High', option_id: 4}]
                            end
        f.update_columns(field_options: options.to_json)
        f.save!
      end
    end
  end
end
