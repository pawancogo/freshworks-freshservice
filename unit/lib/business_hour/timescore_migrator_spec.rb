# frozen_string_literal: true
require "#{ROOT}/lib/business_hour/timescore_migrator"
RSpec.describe BusinessHour::TimescoreMigrator, type: :unit do
  let(:shards) { %w[shard_1 shard_2] }
  let(:args) { { shards: shards } }
  let(:custom_args) do
    {
      shards: ['shard_1'], sleep_time: 5, sleep_interval_count: 100,
      expiry_time: 3600, options: { joins: :subscription, conditions: ["subscriptions.state IN ('active')"]}
    }
  end
  let(:account) { double('Account', id: 1, business_calendar: [calendar]) }
  let(:work_schedules) { double('WorkSchedulesAssociation') }
  let(:calendar) { double('BusinessCalendar', work_schedules: work_schedules, fullweek: false, weekdays: [1, 2, 3], holiday_data: [['Jan 01', "New Year’s Day"]]) }
  let(:timescore_updater_class) { class_double('TimeScore::Updater') }
  let(:timescore_updater_class_instance) { instance_double('TimeScore::Updater', call: true) }
  subject(:migrator) { described_class.new(args: args, timescore_updater_class: timescore_updater_class) }

  before do
    stub_const('BaseRedis', Class.new)
    stub_const('Sharding', class_double('Sharding').as_stubbed_const)
    stub_const('AccountIterator', class_double('AccountIterator').as_stubbed_const)
    stub_const('TaggedLogWriter', class_double('TaggedLogWriter').as_stubbed_const)
    allow(Sharding).to receive(:all_shards).and_return(shards)
    allow(Sharding).to receive(:run_on_shard).and_yield
    allow(Sharding).to receive(:run_on_replica).and_yield
    allow(AccountIterator).to receive(:each).and_yield(account)
    allow(BaseRedis).to receive(:sismember?).and_return(false)
    allow(BaseRedis).to receive(:sadd)
    allow(BaseRedis).to receive(:set_expiry)
    allow(BaseRedis).to receive(:set_key)
    allow(BaseRedis).to receive(:get_key).and_return(nil)
    allow(timescore_updater_class).to receive(:new).and_return(timescore_updater_class_instance)
    allow(TaggedLogWriter).to receive(:error)
  end

  describe '#initialize' do
    it 'sets default values when args is empty' do
      migrator = described_class.new(args: {}, timescore_updater_class: timescore_updater_class)
      expect(migrator.shards).to eq(Sharding.all_shards)
      expect(migrator.sleep_time).to eq(2)
      expect(migrator.sleep_interval_count).to eq(300)
      expect(migrator.expiry_time).to eq(86400)
      expect(migrator.options).to eq({})
    end

    it 'sets custom values when args is not empty' do
      migrator = described_class.new(args: custom_args, timescore_updater_class: timescore_updater_class)
      expect(migrator.shards).to eq(custom_args[:shards])
      expect(migrator.sleep_time).to eq(5)
      expect(migrator.sleep_interval_count).to eq(100)
      expect(migrator.expiry_time).to eq(3600)
      expect(migrator.options).to eq(custom_args[:options])
    end
  end

  describe '#migrate_timescores' do
    before do
      allow(migrator).to receive(:log_info)
    end

    it 'processes each shard' do
      expect(migrator).to receive(:process_shard).twice
      migrator.migrate_timescores

      expect(migrator).to have_received(:log_info).with('Business calendar timescore migration for shard shard_1 completed')
      expect(migrator).to have_received(:log_info).with('Business calendar timescore migration for shard shard_2 completed')
    end

    it 'stops processing further shards if stop_migration is true after first shard' do
      allow(migrator).to receive(:process_shard).with('shard_1')
      allow(migrator).to receive(:process_shard).with('shard_2')
      allow(migrator).to receive(:stop_migration?).and_return(false, true)

      migrator.migrate_timescores

      expect(migrator).to have_received(:log_info).with('Business calendar timescore migration for shard shard_1 started')
      expect(migrator).to have_received(:log_info).with('Business calendar timescore migration for shard shard_1 completed')
      expect(migrator).not_to have_received(:log_info).with('Business calendar timescore migration for shard shard_2 completed')
    end
  end

  describe '#process_shard' do
    it 'processes accounts and marks the shard as complete' do
      expect(migrator).to receive(:process_accounts).with('shard_1')
      expect(migrator).to receive(:mark_shard_as_complete).with('shard_1')
      migrator.send(:process_shard, 'shard_1')
    end

    it 'skips processing shards if already completed' do
      allow(migrator).to receive(:migration_completed_for_shard?).with('shard_1').and_return(true)
      expect(migrator).not_to receive(:process_accounts)
      migrator.send(:process_shard, 'shard_1')
    end

    it 'stops processing accounts if stop_migration is true in the mid of shard processing' do
      allow(migrator).to receive(:stop_migration?).and_return(true)
      allow(migrator).to receive(:process_accounts)
      expect(migrator).not_to receive(:mark_shard_as_complete)
      migrator.send(:process_shard, 'shard_1')
    end
  end

  describe '#process_accounts' do
    it 'processes accounts and updates timescores' do
      expect(migrator).to receive(:update_timescore).with(account)
      expect(BaseRedis).to receive(:set_key).with('TIMESCORE_MIGRATION_LAST_COMPLETED_ACCOUNT_shard_1', account.id)
      migrator.send(:process_accounts, 'shard_1')
    end

    it 'should breaks processing accounts if stop_migration is true' do
      allow(migrator).to receive(:stop_migration?).and_return(true)
      expect(migrator).not_to receive(:update_timescore)
      migrator.send(:process_accounts, 'shard_1')
    end

    it 'sleeps after account sleep interval count is met' do
      allow(migrator).to receive(:sleep_interval_count).and_return(1)
      allow(AccountIterator).to receive(:each).and_yield(account).exactly(2).times
      allow(migrator).to receive(:update_timescore)
      expect(migrator).to receive(:sleep).with(2).once
      migrator.send(:process_accounts, 'shard_1')
    end
  end

  describe '#update_timescore' do

    before do
      allow(calendar.work_schedules).to receive(:exists?).and_return(true)
    end

    it 'skips timescore update when days list is empty' do
      allow(calendar).to receive(:weekdays).and_return([])
      expect(timescore_updater_class).not_to receive(:new)
      migrator.send(:update_timescore, account)
    end

    it 'updates timescores for business calendars when it is weekdays' do
      expect(timescore_updater_class).to receive(:new).with(
        business_calendar: calendar,
        days: [1, 2, 3],
        day_type: :workday,
        action: :update
      )
      migrator.send(:update_timescore, account)
    end

    it 'updates timescores for business calendars when it is fullweek' do
      allow(calendar).to receive(:fullweek).and_return(true)
      expect(timescore_updater_class).to receive(:new).with(
        business_calendar: calendar,
        days: ['Jan 01'],
        day_type: :holiday,
        action: :update
      )
      migrator.send(:update_timescore, account)
    end

    it 'skips timescore update when calendar have no work schedules' do
      allow(calendar.work_schedules).to receive(:exists?).and_return(false)
      expect(timescore_updater_class).not_to receive(:new)
      migrator.send(:update_timescore, account)
    end
  end

  describe '#migration_completed_for_shard?' do
    it 'checks if migration is completed for a shard' do
      expect(BaseRedis).to receive(:sismember?).with('TIMESCORE_MIGRATION_COMPLETED_SHARDS', 'shard_1')
      migrator.send(:migration_completed_for_shard?, 'shard_1')
    end
  end

  describe '#mark_shard_as_complete' do
    it 'marks a shard as complete in redis' do
      expect(BaseRedis).to receive(:sadd).with('TIMESCORE_MIGRATION_COMPLETED_SHARDS', 'shard_1')
      migrator.send(:mark_shard_as_complete, 'shard_1')
    end
  end

  describe '#set_expiry_for_redis_keys' do
    it 'sets expiry for redis keys' do
      expect(BaseRedis).to receive(:set_expiry).with('TIMESCORE_MIGRATION_LAST_COMPLETED_ACCOUNT_shard_1', 86400)
      expect(BaseRedis).to receive(:set_expiry).with('TIMESCORE_MIGRATION_COMPLETED_SHARDS', 86400)
      migrator.send(:set_expiry_for_redis_keys, 'shard_1')
    end
  end

  describe '#stop_migration?' do
    it 'returns true if stop_migration key is true' do
      allow(BaseRedis).to receive(:get_key).with('STOP_TIMESCORE_MIGRATION').and_return('true')
      expect(migrator.send(:stop_migration?)).to eq(true)
    end

    it 'returns false if stop_migration key is nil' do
      allow(BaseRedis).to receive(:get_key).with('STOP_TIMESCORE_MIGRATION').and_return(nil)
      expect(migrator.send(:stop_migration?)).to eq(false)
    end

    it 'returns false if stop_migration key is false' do
      allow(BaseRedis).to receive(:get_key).with('STOP_TIMESCORE_MIGRATION').and_return('false')
      expect(migrator.send(:stop_migration?)).to eq(false)
    end
  end

  describe '#find_in_batches_options' do
    it 'returns options with start from redis last account' do
      allow(BaseRedis).to receive(:get_key).and_return('2')
      expect(migrator.send(:find_in_batches_options, 'shard_1')).to eq({ find_in_batches: { start: 2 } })
    end
  end

  describe '#log_info' do
    let(:message) { 'Business calendar timescore migration for shard shard_1 started' }

    it 'logs the message with TIMESCORE_MIGRATION tag' do
      allow(TaggedLogWriter).to receive(:error)
      migrator.send(:log_info, message)
      expect(TaggedLogWriter).to have_received(:error).with(msg: message, tag: 'TIMESCORE_MIGRATION')
    end
  end
end
