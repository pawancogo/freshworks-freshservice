# frozen_string_literal: true
require 'spec_helper'

RSpec.describe SidekiqMigrationQueue do
  class SecondLevelWorker < BaseWorker
    sidekiq_options queue: :dummy
    def perform(args)
      puts "nothing"
    end
  end

  class DummyWorker < BaseWorker
    sidekiq_options queue: :dummy
    def perform(args)
      SidekiqWorker.enqueue(SecondLevelWorker, {})
    end
  end

  class MigWorker < BaseWorker
    sidekiq_options queue: :adhoc_backend_migration
    def perform(args)
      SidekiqWorker.enqueue(DummyWorker, {})
    end
  end

  class SupremeOneDwnStmWorker < BaseWorker
    sidekiq_options queue: :code_console_execution
    def perform(args)
      SidekiqWorker.enqueue(DummyWorker, {})
    end
  end

  class SupremeOneRdOnlyWorker < BaseWorker
    sidekiq_options queue: :code_console_execution_read_only
    def perform(args)
      SidekiqWorker.enqueue(DummyWorker, {})
    end
  end

  class DiscDwnStmWorker < BaseWorker
    sidekiq_options queue: :probe
    def perform(args)
      SidekiqWorker.enqueue(DummyWorker, {})
    end
  end

  describe 'SidekiqMigrationQueue' do

    it 'should process job in migration queue, when migration queue enabled' do
      Current::MigrationQueue.enable_migration_queue!
      old_size = Sidekiq::Queues.jobs_by_queue['migration_queue'].count
      SidekiqWorker.enqueue(DummyWorker, {})
      new_size = Sidekiq::Queues.jobs_by_queue['migration_queue'].count
      RequestStore[:migration_queue] = nil
      expect(new_size).to eq(old_size + 1)
    end

    it 'should process job in actual queue, when migration queue not enabled' do
      RequestStore[:migration_queue] = nil
      old_size = Sidekiq::Queues.jobs_by_queue['dummy'].count
      SidekiqWorker.enqueue(DummyWorker, {})
      new_size = Sidekiq::Queues.jobs_by_queue['dummy'].count
      expect(new_size).to eq(old_size + 1)
    end

    it 'should set request store when enable adhoc_downstream' do
      RequestStore[:adhoc_downstream] = nil
      Current::MigrationQueue.enable_adhoc_downstream!
      expect(Current::MigrationQueue.adhoc_downstream_enabled?).to eq(true)
    end

    it 'should set request store when enable supreme_console_worker' do
      RequestStore[:supreme_console_worker] = nil
      Current::MigrationQueue.enable_supreme_console_worker!
      expect(Current::MigrationQueue.supreme_console_worker_enabled?).to eq(true)
    end

    it 'should set request store when enable supreme_console_read_only_worker' do
      RequestStore[:supreme_console_read_only_worker] = nil
      Current::MigrationQueue.enable_supreme_console_read_only_worker!
      expect(Current::MigrationQueue.supreme_console_read_only_worker_enabled?).to eq(true)
    end

    it 'should enable adhoc_downstream when queue is adhoc_backend_migration' do
      expect(SidekiqMigrationQueue.adhoc_downstream?("adhoc_backend_migration")).to eq(true)
    end

    it 'should enable adhoc_downstream when queue is adhoc_mig_downstream' do
      expect(SidekiqMigrationQueue.adhoc_downstream?("adhoc_mig_downstream")).to eq(true)
    end

    it 'should not enable adhoc_downstream when queue is not adhoc_mig_downstream or adhoc_backend_migration' do
      expect(SidekiqMigrationQueue.adhoc_downstream?("dummy")).to eq(false)
    end

    it 'should enable supremeone_downstream when queue is supremeone' do
      expect(SidekiqMigrationQueue.supreme_console_worker?("supremeone")).to eq(true)
    end

    it 'should enable supremeone_downstream when queue is supremeone_downstream' do
      expect(SidekiqMigrationQueue.supreme_console_worker?("supremeone_downstream")).to eq(true)
    end

    it 'should not enable supremeone_downstream when queue is not supremeone_downstream or supremeone' do
      expect(SidekiqMigrationQueue.supreme_console_worker?("dummy")).to eq(false)
    end

    it 'should return true when queue is heavyjob_agent' do
      expect(SidekiqMigrationQueue.discovery_sidekiq_worker?("heavyjob_agent")).to eq(true)
    end

    it 'should return false when queue is not heavyjob_agent' do
      expect(SidekiqMigrationQueue.discovery_sidekiq_worker?("dummy")).to eq(false)
    end

    it 'should enqueue job to migration downstream when job processed in adhoc_backend_migration' do
      old_size = Sidekiq::Queues.jobs_by_queue['adhoc_mig_downstream'].count
      Account.first.make_current
      SidekiqWorker.enqueue(MigWorker, {})
      allow(Current::MigrationQueue).to(receive(:adhoc_downstream_enabled?).and_return(true))
      MigWorker.drain
      new_size = Sidekiq::Queues.jobs_by_queue['adhoc_mig_downstream'].count
      expect(new_size).to eq(old_size + 1)
    end

    it 'should enqueue job to migration downstream when job processed in adhoc_mig_downstream in second level' do
      old_size = Sidekiq::Queues.jobs_by_queue['adhoc_mig_downstream'].count
      Account.first.make_current
      SidekiqWorker.enqueue(MigWorker, {})
      allow(Current::MigrationQueue).to(receive(:adhoc_downstream_enabled?).and_return(true))
      MigWorker.drain
      DummyWorker.drain
      new_size = Sidekiq::Queues.jobs_by_queue['adhoc_mig_downstream'].count
      expect(new_size).to eq(old_size + 1)
    end

    it 'should not enqueue job to migration downstream when job processed in actual queue' do
      old_size = Sidekiq::Queues.jobs_by_queue['dummy'].count
      Account.first.make_current
      SidekiqWorker.enqueue(DummyWorker, {})
      allow(Current::MigrationQueue).to(receive(:adhoc_downstream_enabled?).and_return(false))
      new_size = Sidekiq::Queues.jobs_by_queue['dummy'].count
      expect(new_size).to eq(old_size + 1)
    end

    it 'should enqueue job to migration downstream when job processed in adhoc_backend_migration' do
      old_size = Sidekiq::Queues.jobs_by_queue['supremeone_downstream'].count
      Account.first.make_current
      SidekiqWorker.enqueue(SupremeOneDwnStmWorker, {})
      allow(Current::MigrationQueue).to(receive(:supreme_console_worker_enabled?).and_return(true))
      SupremeOneDwnStmWorker.drain
      new_size = Sidekiq::Queues.jobs_by_queue['supremeone_downstream'].count
      expect(new_size).to eq(old_size + 1)
    end

    it 'should not enqueue job to supreme one downstream when job processed in actual queue' do
      old_size = Sidekiq::Queues.jobs_by_queue['dummy'].count
      Account.first.make_current
      SidekiqWorker.enqueue(DummyWorker, {})
      allow(Current::MigrationQueue).to(receive(:supreme_console_worker_enabled?).and_return(false))
      new_size = Sidekiq::Queues.jobs_by_queue['dummy'].count
      expect(new_size).to eq(old_size + 1)
    end

    it 'should enqueue job to supremeone read only when job processed in supremeone read only queues' do
      old_size = Sidekiq::Queues.jobs_by_queue['supremeone_read_only'].count
      Account.first.make_current
      SidekiqWorker.enqueue(SupremeOneRdOnlyWorker, {})
      allow(Current::MigrationQueue).to(receive(:supreme_console_read_only_worker_enabled?).and_return(true))
      SupremeOneRdOnlyWorker.drain
      new_size = Sidekiq::Queues.jobs_by_queue['supremeone_read_only'].count
      expect(new_size).to eq(old_size + 1)
    end

    it 'should not enqueue job to supremeone read only when job processed in actual queue' do
      old_size = Sidekiq::Queues.jobs_by_queue['dummy'].count
      Account.first.make_current
      SidekiqWorker.enqueue(DummyWorker, {})
      allow(Current::MigrationQueue).to(receive(:supreme_console_read_only_worker_enabled?).and_return(false))
      new_size = Sidekiq::Queues.jobs_by_queue['dummy'].count
      expect(new_size).to eq(old_size + 1)
    end

    it "if slow queue is taken more priority than adhoc_backend_migration" do
      BaseRedis.sadd(Redis::RedisKeys::BG_BLACKLIST_SLOW_QUEUES, 'adhoc_backend_migration')
      allow(Current::MigrationQueue).to receive(:adhoc_downstream_enabled?).and_return(false)
      SidekiqWorker.enqueue(MigWorker, {})
      expect(Current::MigrationQueue).not_to have_received(:adhoc_downstream_enabled?) # Check if not called_enabled?
      BaseRedis.srem(Redis::RedisKeys::BG_BLACKLIST_SLOW_QUEUES, 'adhoc_backend_migration')
    end

    it 'should not enqueue job to discovery downstream when job processed in queues other than discovery queue' do
      old_size = Sidekiq::Queues.jobs_by_queue['dummy'].count
      Account.first.make_current
      SidekiqWorker.enqueue(DummyWorker, {})
      allow(Current::MigrationQueue).to(receive(:discovery_downstream_enabled?).and_return(false))
      new_size = Sidekiq::Queues.jobs_by_queue['dummy'].count
      expect(new_size).to eq(old_size + 1)
    end

    it 'should enqueue job to discovery downstream when job processed in discovery queue' do
      old_size = Sidekiq::Queues.jobs_by_queue['heavyjob_agent'].count
      Account.first.make_current
      SidekiqWorker.enqueue(DiscDwnStmWorker, {})
      allow(Current::MigrationQueue).to(receive(:discovery_downstream_enabled?).and_return(true))
      DiscDwnStmWorker.drain
      new_size = Sidekiq::Queues.jobs_by_queue['disc_downstream'].count
      expect(new_size).to eq(old_size + 1)
    end

  end
end
