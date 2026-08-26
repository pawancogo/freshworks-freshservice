# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Middleware::Sidekiq::Server::BeforePerform do

  include Redis::RedisKeys
  include Redis::OthersRedis

  it 'should reset the email config' do
    Thread.current[:email_config] = @account.primary_email_config
    described_class.new.call(BaseWorker, { 'args' => [{}] }, :default) { true }
    expect(Thread.current[:email_config]).to be_nil
  end

  # To-do: Need to remove these cases once Sidekiq-Pro is updated to version 5.2
  describe "Restart case" do
    before(:each) do
      @jid = DateTime.now.to_s
      allow(BaseWorker).to receive(:jid).and_return(@jid)
    end

    after(:each) do
      remove_others_redis_key(@redis_key)
    end

    it 'should clear redis count when restart_limit is defined' do
      Account.first.make_current
      @redis_key = Redis::RedisKeys.multi_key(:limit_sidekiq_restart, Account.current&.id, @jid)
      set_others_redis_key(@redis_key, "1")
      expect { |b| described_class.new.call(BaseWorker, { 'args' => [{}], 'restart_limit' => 3 }, :default, &b) }.to yield_control
      expect(get_others_redis_key(@redis_key)).to eq(nil)
    end

    it 'should clear redis count when restart_limit is defined and current account is nil' do
      allow(Account).to receive(:current).and_return(nil)
      @redis_key = Redis::RedisKeys.multi_key(:limit_sidekiq_restart, Account.current&.id, @jid)
      set_others_redis_key(@redis_key, "1")
      expect { |b| described_class.new.call(BaseWorker, { 'args' => [{}], 'restart_limit' => 3 }, :default, &b) }.to yield_control
      expect(get_others_redis_key(@redis_key)).to eq(nil)
    end
  end

  it 'should enable migration queue when thread variable set' do
    allow(Account).to receive(:current).and_return(nil)
    allow_any_instance_of(described_class).to receive(:clear_thread_local_data).and_return(nil)
    allow(SidekiqMigrationQueue).to receive(:migration_queue?).and_return(true)
    expect { |b| described_class.new.call(BaseWorker, { 'args' => [{}] }, :default, &b) }.to yield_control
    expect(Current::MigrationQueue.migration_queue_enabled?).to eq(true)
  end

  it 'should not enable migration queue when thread variable not set' do
    allow(Account).to receive(:current).and_return(nil)
    allow_any_instance_of(described_class).to receive(:clear_thread_local_data).and_return(nil)
    allow(SidekiqMigrationQueue).to receive(:migration_queue?).and_return(false)
    expect { |b| described_class.new.call(BaseWorker, { 'args' => [{}] }, :default, &b) }.to yield_control
    expect(Current::MigrationQueue.migration_queue_enabled?).to eq(false)
  end

  it 'should enable migration downstream queue for adhoc_backend_migration queue' do
    allow(Account).to receive(:current).and_return(nil)
    allow_any_instance_of(described_class).to receive(:clear_thread_local_data).and_return(nil)
    allow(SidekiqMigrationQueue).to receive(:adhoc_downstream?).and_return(true)
    expect { |b| described_class.new.call(BaseWorker, { 'args' => [{}] }, :adhoc_backend_migration, &b) }.to yield_control
    expect(Current::MigrationQueue.adhoc_downstream_enabled?).to eq(true)
  end

  it 'should enable migration downstream queue for adhoc_mig_downstream queue' do
    allow(Account).to receive(:current).and_return(nil)
    allow_any_instance_of(described_class).to receive(:clear_thread_local_data).and_return(nil)
    allow(SidekiqMigrationQueue).to receive(:adhoc_downstream?).and_return(true)
    expect { |b| described_class.new.call(BaseWorker, { 'args' => [{}] }, :adhoc_mig_downstream, &b) }.to yield_control
    expect(Current::MigrationQueue.adhoc_downstream_enabled?).to eq(true)
  end

  it 'should not enable migration downstream queue for non adhoc queues' do
    allow(Account).to receive(:current).and_return(nil)
    allow_any_instance_of(described_class).to receive(:clear_thread_local_data).and_return(nil)
    expect { |b| described_class.new.call(BaseWorker, { 'args' => [{}] }, :default, &b) }.to yield_control
    expect(Current::MigrationQueue.adhoc_downstream_enabled?).to eq(false)
  end

  it 'should enable supreme one queue when thread variable set' do
    allow(Account).to receive(:current).and_return(nil)
    allow_any_instance_of(described_class).to receive(:clear_thread_local_data).and_return(nil)
    allow(SidekiqMigrationQueue).to receive(:supreme_console_worker?).and_return(true)
    expect { |b| described_class.new.call(BaseWorker, { 'args' => [{}] }, :default, &b) }.to yield_control
    expect(Current::MigrationQueue.supreme_console_worker_enabled?).to eq(true)
  end

  it 'should enable supremeone read only queue when thread variable set' do
    allow(Account).to receive(:current).and_return(nil)
    allow_any_instance_of(described_class).to receive(:clear_thread_local_data).and_return(nil)
    allow(SidekiqMigrationQueue).to receive(:supreme_console_read_only_worker?).and_return(true)
    expect { |b| described_class.new.call(BaseWorker, { 'args' => [{}] }, :default, &b) }.to yield_control
    expect(Current::MigrationQueue.supreme_console_read_only_worker_enabled?).to eq(true)
  end

  it 'should not enable supreme one queue when thread variable not set' do
    allow(Account).to receive(:current).and_return(nil)
    allow_any_instance_of(described_class).to receive(:clear_thread_local_data).and_return(nil)
    allow(SidekiqMigrationQueue).to receive(:supreme_console_worker?).and_return(false)
    expect { |b| described_class.new.call(BaseWorker, { 'args' => [{}] }, :default, &b) }.to yield_control
    expect(Current::MigrationQueue.supreme_console_worker_enabled?).to eq(false)
  end

  it 'should not enable supremeone read only queue when thread variable not set' do
    allow(Account).to receive(:current).and_return(nil)
    allow_any_instance_of(described_class).to receive(:clear_thread_local_data).and_return(nil)
    allow(SidekiqMigrationQueue).to receive(:supreme_console_read_only_worker?).and_return(false)
    expect { |b| described_class.new.call(BaseWorker, { 'args' => [{}] }, :default, &b) }.to yield_control
    expect(Current::MigrationQueue.supreme_console_read_only_worker_enabled?).to eq(false)
  end

  it 'logs job details with job_tag if available' do
    allow(Sidekiq::JobLogWriter).to receive(:log_details).and_return(true)
    allow_any_instance_of(BaseWorker).to receive(:job_tag).and_return('sample')
    obj = described_class.new
    expect(obj.send(:set_job_tag, BaseWorker.new, { 'args' => [{}]})).to eq('sample')
    expect(obj.send(:log_details, { 'args' => [{}]}, {})).to eq(true)
  end

  it 'should enable disc downstream queue for heavyjob_agent queue' do
    allow(Account).to receive(:current).and_return(nil)
    allow_any_instance_of(described_class).to receive(:clear_thread_local_data).and_return(nil)
    allow(SidekiqMigrationQueue).to receive(:discovery_sidekiq_worker?).and_return(true)
    expect { |b| described_class.new.call(BaseWorker, { 'args' => [{}] }, :default, &b) }.to yield_control
    expect(Current::MigrationQueue.discovery_downstream_enabled?).to eq(true)
  end

  it 'should not enable disc downstream downstream queue for non heavyjob_agent queues' do
    allow(Account).to receive(:current).and_return(nil)
    allow_any_instance_of(described_class).to receive(:clear_thread_local_data).and_return(nil)
    expect { |b| described_class.new.call(BaseWorker, { 'args' => [{}] }, :default, &b) }.to yield_control
    expect(Current::MigrationQueue.discovery_downstream_enabled?).to eq(false)
  end

  it 'should enable disc downstream queue for disc_downstream queue' do
    allow(Account).to receive(:current).and_return(nil)
    allow_any_instance_of(described_class).to receive(:clear_thread_local_data).and_return(nil)
    allow(SidekiqMigrationQueue).to receive(:discovery_downstream_worker?).and_return(true)
    expect { |b| described_class.new.call(BaseWorker, { 'args' => [{}] }, :default, &b) }.to yield_control
    expect(Current::MigrationQueue.discovery_downstream_enabled?).to eq(true)
  end

  it 'should not enable disc downstream downstream queue for non disc_downstream queues' do
    allow(Account).to receive(:current).and_return(nil)
    allow_any_instance_of(described_class).to receive(:clear_thread_local_data).and_return(nil)
    expect { |b| described_class.new.call(BaseWorker, { 'args' => [{}] }, :default, &b) }.to yield_control
    expect(Current::MigrationQueue.discovery_downstream_enabled?).to eq(false)
  end

  describe 'partner_migration flag' do
    let(:account) { Account.first }

    before(:each) do
      account.make_current
      ::Current::PartnerMigration.disable_partner_migration!
      allow_any_instance_of(described_class).to receive(:clear_thread_local_data).and_return(nil)
    end

    context 'when partner_migration flag is set' do
      it 'should enable partner migration' do
        allow(EmailNotification).to receive(:disable_notification)

        described_class.new.call(BaseWorker, { 'args' => [{}], 'partner_migration' => true }, :default) { true }

        expect(::Current::PartnerMigration.partner_migration_enabled?).to eq(true)
      end
    end

    context 'when partner_migration flag is not set' do
      it 'should disable partner migration' do
        allow(EmailNotification).to receive(:disable_notification)

        described_class.new.call(BaseWorker, { 'args' => [{}] }, :default) { true }

        expect(::Current::PartnerMigration.partner_migration_enabled?).to eq(false)
      end

      it 'should not disable email notifications' do
        expect(EmailNotification).not_to receive(:disable_notification)

        described_class.new.call(BaseWorker, { 'args' => [{}] }, :default) { true }
      end
    end

    context 'when partner_migration flag is false' do
      it 'should not set partner_migration configurations' do
        expect(EmailNotification).not_to receive(:disable_notification)

        described_class.new.call(BaseWorker, { 'args' => [{}], 'partner_migration' => false }, :default) { true }

        expect(::Current::PartnerMigration.partner_migration_enabled?).to eq(false)
      end
    end

    context 'account_id resolution and thread-local variables' do
      before(:each) do
        # Clear any existing thread-local variables
        Thread.current["notifications_#{account.id}"] = nil
      end

      # The middleware writes Thread.current["notifications_<account_id>"] for
      # partner-migration jobs and never clears it on its own (the next job's
      # before_perform overwrites it). Without this sweep, the last example
      # leaves the shared Account.first id polluted with
      # DISABLE_NOTIFICATION_BULK_APIS, which carries over to integration specs
      # and makes EmailNotification#requester_notification? return false even
      # for rows whose column is true (see ITIL_DISABLE_NOTIFICATION).
      after(:each) do
        Thread.current.keys.grep(/\Anotifications_/).each do |key|
          Thread.current[key] = nil
        end
      end

      it 'should use account_id from msg when provided' do
        test_account_id = Faker::Number.number(digits: 5)
        described_class.new.call(BaseWorker, { 'args' => [{}], 'partner_migration' => true, 'account_id' => test_account_id }, :default) { true }

        expect(::Current::PartnerMigration.partner_migration_enabled?).to eq(true)
        expect(Thread.current["notifications_#{test_account_id}"]).to eq(::EmailNotification::DISABLE_NOTIFICATION_BULK_APIS)
      end

      it 'should use account_id from params when msg account_id is not provided' do
        test_account_id = Faker::Number.number(digits: 5)
        described_class.new.call(BaseWorker, { 'args' => [{ account_id: test_account_id }], 'partner_migration' => true }, :default) { true }

        expect(::Current::PartnerMigration.partner_migration_enabled?).to eq(true)
        expect(Thread.current["notifications_#{test_account_id}"]).to eq(::EmailNotification::DISABLE_NOTIFICATION_BULK_APIS)
      end

      it 'should use Account.current.id when neither msg nor params account_id is provided' do
        described_class.new.call(BaseWorker, { 'args' => [{}], 'partner_migration' => true }, :default) { true }

        expect(::Current::PartnerMigration.partner_migration_enabled?).to eq(true)
        expect(Thread.current["notifications_#{account.id}"]).to eq(::EmailNotification::DISABLE_NOTIFICATION_BULK_APIS)
      end

      it 'should prioritize msg account_id over params account_id' do
        msg_account_id = Faker::Number.number(digits: 5)
        params_account_id = Faker::Number.number(digits: 5)
        described_class.new.call(BaseWorker, { 'args' => [{ account_id: params_account_id }], 'partner_migration' => true, 'account_id' => msg_account_id }, :default) { true }

        expect(::Current::PartnerMigration.partner_migration_enabled?).to eq(true)
        expect(Thread.current["notifications_#{msg_account_id}"]).to eq(::EmailNotification::DISABLE_NOTIFICATION_BULK_APIS)
        # Ensure params account_id was not used
        expect(Thread.current["notifications_#{params_account_id}"]).to be_nil
      end

      it 'should set notifications thread variable to DISABLE_NOTIFICATION_BULK_APIS constant' do
        described_class.new.call(BaseWorker, { 'args' => [{}], 'partner_migration' => true }, :default) { true }

        expect(Thread.current["notifications_#{account.id}"]).to eq(::EmailNotification::DISABLE_NOTIFICATION_BULK_APIS)
      end

      it 'should not set thread variables when partner_migration is false' do
        described_class.new.call(BaseWorker, { 'args' => [{}], 'partner_migration' => false }, :default) { true }

        expect(::Current::PartnerMigration.partner_migration_enabled?).to eq(false)
        expect(Thread.current["notifications_#{account.id}"]).to be_nil
      end

      it 'should set partner_migration in RequestStore even when account_id is nil' do
        Account.reset_current_account
        described_class.new.call(BaseWorker, { 'args' => [{}], 'partner_migration' => true }, :default) { true }
        expect(::Current::PartnerMigration.partner_migration_enabled?).to eq(true)
      end
    end
  end
end
