# frozen_string_literal: true
require 'spec_helper'

RSpec.describe PurgeSuspendedAccounts do

  context '#perform' do

    before(:each) do
      Sidekiq::Worker.clear_all
    end

    describe 'cool off period more than 90 days' do
      before_all do
        subscription = @account.subscription
        subscription.update_columns(state: 'suspended', cancelled_at: Time.zone.now - 91.days)
      end

      it 'should remove suspended accounts when account is not sandbox' do
        clear_account_data_messages = 0
        allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
        Sidekiq::Testing.fake! do
          allow(MigrationTemplates).to receive(:process)
          described_class.new.perform({ account_id: @account.id})
          Sidekiq::Queues.jobs_by_queue['clear_account_data']&.each do |job|
            clear_account_data_messages += 1 if job['class'] == 'ClearAccountData' && job['args'][0]['account_id'] == @account.subscription.account_id
          end
          expect(clear_account_data_messages > 0).to be true
          expect(MigrationTemplates).to have_received(:process).with(
            'job_for_all_shards',
            { klass: 'PurgeDraftAttachments', set_queue: :purge_draft_attachment, retry: 3, raise_exception: true }
          ).once
        end
      ensure
        BaseRedis.remove_key(Itil::RedisKeys::PURGE_TIME_PERIOD)
      end

      it 'should remove suspended accounts when account is sandbox' do
        allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(true)
        allow_any_instance_of(Account).to receive(:ws_prod?).and_return(true)
        Sidekiq::Testing.fake! do
          allow(MigrationTemplates).to receive(:process)
          described_class.new.perform({ account_id: @account.id})
          expect(MigrationTemplates).to have_received(:process).with(
            'job_for_all_shards',
            { klass: 'PurgeDraftAttachments', set_queue: :purge_draft_attachment, retry: 3, raise_exception: true }
          ).once
          expect(Scheduler::KairosScheduler.jobs.size > 0).to be true
        end
      end

      it 'raise exception' do
        allow_any_instance_of(::Subscription).to receive(:account).and_return(nil)
        Sidekiq::Testing.fake! do
          expect(NewRelic::Agent).to receive(:notice_error).at_least(:once)
          response = described_class.new.perform({ account_id: @account.id})
          response.should_not be nil
          Sidekiq::Queues.jobs_by_queue['clear_account_data']&.each do |job|
            @purge_draft_attachments_messages += 1 if job['class'] == 'PurgeDraftAttachments'
          end
          expect(Scheduler::KairosScheduler.jobs.size > 0).to be false
        end
      end
    end

    describe 'cool off period more than 7 days & env is staging' do

      it 'should remove accounts when account when cool off period is more than 7 days' do
        subscription = @account.subscription
        subscription.update_columns(state: 'suspended', cancelled_at: Time.zone.now - 8.days)

        clear_account_data_messages = 0
        allow(Rails.env).to receive(:staging?).and_return(true)
        allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
        Sidekiq::Testing.fake! do
          allow(MigrationTemplates).to receive(:process)
          described_class.new.perform({ account_id: @account.id})
          Sidekiq::Queues.jobs_by_queue['clear_account_data']&.each do |job|
            clear_account_data_messages += 1 if job['class'] == 'ClearAccountData' && job['args'][0]['account_id'] == @account.subscription.account_id
          end
          expect(clear_account_data_messages > 0).to be true
          expect(MigrationTemplates).to have_received(:process).with(
            'job_for_all_shards',
            { klass: 'PurgeDraftAttachments', set_queue: :purge_draft_attachment, retry: 3, raise_exception: true }
          ).once
        end
      end

      it 'should not remove accounts when env is not staging' do
        subscription = @account.subscription
        subscription.state = 'suspended'
        subscription.cancelled_at = Time.zone.now - 8.days
        subscription.save!(validate: false)

        clear_account_data_messages = 0
        allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
        Sidekiq::Testing.fake! do
          allow(MigrationTemplates).to receive(:process)
          described_class.new.perform({ account_id: @account.id})
          Sidekiq::Queues.jobs_by_queue['clear_account_data']&.each do |job|
            clear_account_data_messages += 1 if job['class'] == 'ClearAccountData' && job['args'][0]['account_id'] == @account.subscription.account_id
          end
          expect(clear_account_data_messages > 0).to be false
        end
      end
    end

    describe 'cool off period more than x days via redis key & env is staging' do

      it 'should remove accounts when account when cool off period is more than 3 days' do
        BaseRedis.set_key(:purge_suspended_accounts_cool_off_period, 3)
        subscription = @account.subscription
        subscription.update_columns(state: 'suspended', cancelled_at: Time.zone.now - 4.days)

        clear_account_data_messages = 0
        allow(Rails.env).to receive(:staging?).and_return(true)
        allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
        Sidekiq::Testing.fake! do
          allow(MigrationTemplates).to receive(:process)
          described_class.new.perform({ account_id: @account.id})
          Sidekiq::Queues.jobs_by_queue['clear_account_data']&.each do |job|
            clear_account_data_messages += 1 if job['class'] == 'ClearAccountData' && job['args'][0]['account_id'] == @account.subscription.account_id
          end
          expect(clear_account_data_messages > 0).to be true
          expect(MigrationTemplates).to have_received(:process).with(
            'job_for_all_shards',
            { klass: 'PurgeDraftAttachments', set_queue: :purge_draft_attachment, retry: 3, raise_exception: true }
          ).once
        end
      ensure
        BaseRedis.remove_key(:purge_suspended_accounts_cool_off_period)
      end

      it 'should not remove accounts when env is not staging' do
        BaseRedis.set_key(:purge_suspended_accounts_cool_off_period, 3)
        subscription = @account.subscription
        subscription.state = 'suspended'
        subscription.cancelled_at = Time.zone.now - 2.days
        subscription.save!(validate: false)
        allow(Rails.env).to receive(:staging?).and_return(true)
        clear_account_data_messages = 0
        allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
        Sidekiq::Testing.fake! do
          allow(MigrationTemplates).to receive(:process)
          described_class.new.perform({ account_id: @account.id})
          Sidekiq::Queues.jobs_by_queue['clear_account_data']&.each do |job|
            clear_account_data_messages += 1 if job['class'] == 'ClearAccountData' && job['args'][0]['account_id'] == @account.subscription.account_id
          end
          expect(clear_account_data_messages > 0).to be false
        end
      ensure
        BaseRedis.remove_key(:purge_suspended_accounts_cool_off_period)
      end
    end
  end

  context '#perform on esm accounts' do
    before_all do
      @account.make_current
      subscription = @account.subscription
      subscription.update_columns(state: 'suspended', cancelled_at: Time.zone.now - 91.days)
    end

    before(:each) do
      Sidekiq::Worker.clear_all
    end

    it 'should remove suspended accounts when account is sandbox and esm' do
      allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(true)
      Sidekiq::Testing.fake! do
        allow(MigrationTemplates).to receive(:process)
        described_class.new.perform({ account_id: @account.id})
        expect(MigrationTemplates).to have_received(:process).with(
          'job_for_all_shards',
          { klass: 'PurgeDraftAttachments', set_queue: :purge_draft_attachment, retry: 3, raise_exception: true }
        ).once
      end
    end

    it 'should remove suspended accounts when account is esm and sandbox belong to particular workspace' do
      allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(true)
      allow_any_instance_of(Account).to receive(:ws_prod?).and_return(true)
      Sidekiq::Testing.fake! do
        allow(MigrationTemplates).to receive(:process)
        described_class.new.perform({ account_id: @account.id})
        expect(MigrationTemplates).to have_received(:process).with(
          'job_for_all_shards',
          { klass: 'PurgeDraftAttachments', set_queue: :purge_draft_attachment, retry: 3, raise_exception: true }
        ).once
        expect(Scheduler::KairosScheduler.jobs.size > 0).to be true
        expect(Scheduler::KairosScheduler.jobs[0]['args'][0]['webhook_params'].include?('workspace_id')).to be true
      end
    end
  end

  after(:all) do
    @account.make_current
  end
end
