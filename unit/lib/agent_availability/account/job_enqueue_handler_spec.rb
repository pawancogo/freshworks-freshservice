# frozen_string_literal: true
require "#{ROOT}/lib/agent_availability/account/job_enqueue_handler"
RSpec.describe AgentAvailability::Account::JobEnqueueHandler, type: :unit do
  let(:time) { Time.now.utc.iso8601 }
  let(:shard) { 'shard_1' }
  let(:day_type) { :workday }
  let(:time_score) { 123456 }
  let(:job_type) { :on }
  let(:args) do
    {
      time: time,
      shard: shard,
      day_type: day_type,
      time_score: time_score,
      job_type: job_type
    }
  end
  let(:account1) { double('Account', id: 1, make_current: true, itsm_agent_availability?: true, subscription_from_cache: double('Subscription', suspended?: false)) }
  let(:account2) { double('Account', id: 2, make_current: true, itsm_agent_availability?: true, subscription_from_cache: double('Subscription', suspended?: false)) }
  let(:business_calendar_ids) { [1, 2] }

  let(:accounts_with_business_calendars) do
    {
      account1.id => business_calendar_ids,
      account2.id => business_calendar_ids
    }
  end
  let(:redis_key) { 'availability:rediskey' }
  let(:calendar_fetcher_instance) { instance_double('BusinessCalendarFetcher', call: accounts_with_business_calendars) }
  let(:handler) do
    described_class.new(args: args)
  end

  before do
    stub_const('Sharding', class_double('Sharding').as_stubbed_const)
    stub_const('Account', class_double('Account').as_stubbed_const)
    stub_const('AgentAvailability::Account::Updater', class_double('AgentAvailability::Account::Updater').as_stubbed_const)
    stub_const('RedisKeyUtil', class_double('RedisKeyUtil').as_stubbed_const)
    stub_const('SidekiqWorker', class_double('SidekiqWorker').as_stubbed_const)

    allow(Sharding).to receive(:run_on_shard).with(shard).and_yield
    allow(Sharding).to receive(:run_on_replica).and_yield

    allow(AgentAvailability::Account::BusinessCalendarFetcher).to receive(:new)
      .with(redis_key: redis_key, time: Time.iso8601(time), day_type: day_type)
      .and_return(calendar_fetcher_instance)

    allow(RedisKeyUtil).to receive(:build_key)
      .with(day_type: day_type, type: job_type, shard: shard)
      .and_return(redis_key)

    allow(AgentAvailability::JobStatusTracker).to receive(:batch_already_processed?).and_return(false)
    allow(AgentAvailability::JobStatusTracker).to receive(:last_processed_account_key)
      .with(day_type, job_type, shard, time_score)
      .and_return('last_processed_account_id_key')
    allow(AgentAvailability::JobStatusTracker).to receive(:update_last_processed_account)

    allow(Account).to receive(:fetch_by_id).with(account1.id).and_return(account1)
    allow(Account).to receive(:fetch_by_id).with(account2.id).and_return(account2)
    allow(Account).to receive(:reset_current_account)
    allow(Account).to receive(:current).and_return(account1)
    allow(SidekiqWorker).to receive(:enqueue)
  end

  describe '#call' do
    it 'processes accounts in batches and enqueues jobs' do
      handler.call
      expect(SidekiqWorker).to have_received(:enqueue).twice
    end

    it 'enqueues Sidekiq jobs with correct arguments' do
      handler.call

      [account1.id, account2.id].each do |account_id|
        expect(SidekiqWorker).to have_received(:enqueue).with(
          AgentAvailability::Account::Updater,
          {
            account_id: account_id,
            business_calendar_ids: business_calendar_ids,
            job_type: job_type,
            time_score: time_score,
            day_type: day_type
          }
        )
      end
    end

    it 'updates last processed account after each batch' do
      handler.call
      expect(AgentAvailability::JobStatusTracker).to have_received(:update_last_processed_account)
        .with("last_processed_account_id_key", account2.id)
    end

    it 'resets current account after processing each account' do
      handler.call
      expect(Account).to have_received(:reset_current_account).twice
    end

    it 'skips batch if already processed' do
      allow(AgentAvailability::JobStatusTracker).to receive(:batch_already_processed?).and_return(true)
      handler.call
      expect(SidekiqWorker).not_to have_received(:enqueue)
    end

    it 'skips processing if account is not found' do
      allow(Account).to receive(:fetch_by_id).with(account1.id).and_return(nil)

      handler.call

      expect(SidekiqWorker).to have_received(:enqueue).once.with(
        AgentAvailability::Account::Updater,
        {
          account_id: account2.id,
          business_calendar_ids: business_calendar_ids,
          job_type: job_type,
          time_score: time_score,
          day_type: day_type
        }
      )

      expect(Account).to have_received(:reset_current_account).twice
    end

    it 'skips processing if account is suspended' do
      allow(account1.subscription_from_cache).to receive(:suspended?).and_return(true)

      handler.call

      expect(SidekiqWorker).to have_received(:enqueue).once.with(
        AgentAvailability::Account::Updater,
        {
          account_id: account2.id,
          business_calendar_ids: business_calendar_ids,
          job_type: job_type,
          time_score: time_score,
          day_type: day_type
        }
      )

      expect(Account).to have_received(:reset_current_account).twice
    end

    it 'does not enqueue any jobs if no accounts are returned from calendar fetcher' do
      allow(calendar_fetcher_instance).to receive(:call).and_return({})

      handler.call

      expect(SidekiqWorker).not_to have_received(:enqueue)
      expect(Account).not_to have_received(:fetch_by_id)
    end

    it 'logs and continues if an error is raised while processing an account' do
      allow(Account).to receive(:fetch_by_id).with(account1.id).and_raise(StandardError.new("Unexpected error"))
      allow(TaggedLogWriter).to receive(:error)

      handler.call

      expect(TaggedLogWriter).to have_received(:error).with(
        hash_including(
          msg: a_string_including('Unexpected error'),
          tag: 'AGENT-AVAILABILITY-ACCOUNT-JOB-FAILURE'
        )
      )
      expect(SidekiqWorker).to have_received(:enqueue).once
    end

    it 'does not enqueue job when itsm_agent_availability? is false' do
      allow(account1).to receive(:itsm_agent_availability?).and_return(false)

      handler.call

      expect(SidekiqWorker).to have_received(:enqueue).once
    end

    context 'log error' do
      let(:error) { StandardError.new('Unexpected error') }

      before do
        allow(TaggedLogWriter).to receive(:error)
        allow(Account).to receive(:reset_current_account)
      end

      it 'logs the error with Account.current.id when present' do
        allow(Account).to receive(:fetch_by_id).with(account1.id).and_raise(error)
        allow(Account).to receive(:current).and_return(account1)
        allow(SidekiqWorker).to receive(:enqueue)

        handler.call

        expect(TaggedLogWriter).to have_received(:error).with(
          hash_including(
            msg: a_string_including("account: #{account1.id}", 'Unexpected error'),
            tag: 'AGENT-AVAILABILITY-ACCOUNT-JOB-FAILURE'
          )
        )

        expect(SidekiqWorker).to have_received(:enqueue).once
      end

      it 'logs the error even if Account.current is nil' do
        allow(Account).to receive(:fetch_by_id).with(account1.id).and_raise(error)
        allow(Account).to receive(:current).and_return(nil)
        allow(SidekiqWorker).to receive(:enqueue)

        handler.call

        expect(TaggedLogWriter).to have_received(:error).with(
          hash_including(
            msg: a_string_including('account: ', 'Unexpected error'),
            tag: 'AGENT-AVAILABILITY-ACCOUNT-JOB-FAILURE'
          )
        )

        expect(SidekiqWorker).to have_received(:enqueue).once
      end
    end
  end
end
