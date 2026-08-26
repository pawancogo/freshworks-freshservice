# frozen_string_literal: false
require 'spec_helper'

describe Sandbox::SyncWorker do
  include SandboxHelper
  include Sandbox::HelperMethods
  include WorkspacesHelper

  setup :activate_authlogic

  before_all do
    Thread.current[:sandbox_rspec] = true
    ActsAsTenant.current_tenant = @account
    @account.features.sandbox.create
    @account.features.sandbox_display.create
    @account.clear_sandbox_v2!

    @account.make_current
    current_path = Dir.pwd
    path = get_sb_repo_path
    unless dir_exist?(path)
      create_directory(path)
      Dir.chdir path
      system('git init')
      Dir.chdir current_path
    end
  end

  before(:each) do
    log_in(@agent)
  end

  describe 'Sandbox Sync Process' do
    before(:each) do
      @account.make_current
      Thread.current[:sandbox_rspec] = true
    end
    context 'Sandbox Sync Negative Cases ' do
      it 'should give queued branch diff sync sandbox' do
        args = { account_id: @account.id, current_user_email: @agent.email }
        expect(Rails.logger).to receive(:error).once
        Sandbox::SyncWorker.new.perform(args)

        allow_any_instance_of(Account).to receive(:sandbox_account_id).and_return(@account.id)
        expect(Rails.logger).to receive(:error).once
        Sandbox::SyncWorker.new.perform(args)

        expect(Rails.logger).to receive(:error).at_least(:once)
        allow_any_instance_of(SandboxJob).to receive(:mark_as_error!).and_return(true)
        sandbox_job = create_sandbox_job(@account.id, @account.id, SandboxJob::JOB_TYPES[:validate_sandbox])
        Sandbox::SyncWorker.new.perform(args.merge({validate_sync: true }))
      ensure
        sandbox_job.destroy!
      end

      it 'should raise conflit error' do
        allow_any_instance_of(Sandbox::SyncWorker).to receive(:get_diff_content).and_return({ 'workflow/wf_base': { conflict: { '14661898.txt': { name: %w[test testing]}}, sync_error: {}, added: {}}})
        args = { account_id: @account.id, current_user_email: @agent.email }
        expect(Rails.logger).to receive(:error).once
        Sandbox::SyncWorker.new.perform(args)
      end
    end

    context 'Sandbox Sync Positive Cases' do
      before(:each) do
        allow_any_instance_of(Account).to receive(:v2_sandbox?).and_return(false)
        @sandbox_account_id = @account.id
        allow_any_instance_of(Account).to receive(:sandbox_account_id).and_return(@sandbox_account_id)
        ticket_id = SecureRandom.random_number(1000000)
        @branch_diff = { "helpdesk/ticket_field": {
          added: {
            "#{ticket_id}.txt": { id: ticket_id, name: 'test_ticket', label: 'Test Ticket', label_in_portal: 'Test Ticket', description: '', field_type: 'custom_text', position: 22,
              required: false, visible_in_portal: true, editable_in_portal: true, required_in_portal: false, required_for_closure: false, prefered_ff_col: 'ctf_01', state: 1,
              field_options: { meta: { visible_inpprovals_page: false } }, }
            }
          }
        }
        allow_any_instance_of(Sandbox::SyncWorker).to receive(:get_diff_content).and_return(@branch_diff)
      end

      it 'should try resync' do
        args = { account_id: @account.id, current_user_email: @agent.email }
        @account.clear_sandbox_v2!
        allow_any_instance_of(SandboxJob).to receive(:mark_as_completed!).and_return(true)
        allow_any_instance_of(Sandbox::SyncWorker).to receive(:post_data_migration_activities).and_return(true)
        allow_any_instance_of(Sandbox::SyncWorker).to receive(:pre_data_migration_activities).and_return(true)
        sandbox_job = create_sandbox_job(@account.id, @sandbox_account_id, SandboxJob::JOB_TYPES[:sync_sandbox])
        Sandbox::SyncWorker.new.perform(args)
        destroy_job = search_sandbox_job(@account.id, @sandbox_account_id, SandboxJob::JOB_TYPES[:destroy_sandbox], SandboxJob::STATUSES[:in_progress]).last
        expect(destroy_job&.id).should_not be_nil
      ensure
        sandbox_job&.destroy!
        destroy_job&.destroy!
      end

    end
  end

  describe 'ESM Sandbox Sync Process' do
    before(:each) do
      @account.make_current

      @account.workspaces.create({ name: 'Global Settings', account_id: @account.id, display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE })
      @primary_workspace = @account.workspaces.create({ name: 'IT', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it], primary: 1 })

      Thread.current[:sandbox_rspec] = true
    end
    it 'should return if branch_diff is nil' do
      allow_any_instance_of(Sandbox::SyncWorker).to receive(:get_diff_content).and_return(nil)
      args = { account_id: @account.id, current_user_email: @agent.email, workspace_id: @primary_workspace.display_id }
      Sandbox::SyncWorker.new.perform(args)
    ensure
      @account.workspaces.map(&:destroy)

    end
  end
end
