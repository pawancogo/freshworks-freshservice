# frozen_string_literal: true

require 'spec_helper'

RSpec.describe KairosWrapper, type: :unit do
  include KairosWrapper

  before do
    MemoizeUntil.clear_now_for('min', :kairos_migration_stage)
  end

  after do
    MemoizeUntil.clear_now_for('min', :kairos_migration_stage)
  end

  it 'should get the kairos job using get api from low rpm group' do
    args = {id: @account.id , partition: KairosWrapper::LOW_RPM, webhook_params: {to_invoke: 'sandbox_destroy'}}
    result = KairosWrapper.get_job(args)
    expect(JSON[result.body].key?('schedule_time')).to be(true)
  end

  it 'should get the kairos job using get api from recurring group' do
    args = {id: @account.id , partition: KairosWrapper::RECURRING, webhook_params: {to_invoke: 'sandbox_destroy'}}
    result = KairosWrapper.get_job(args)
    expect(JSON[result.body].key?('schedule_time')).to be(true)
  end

  it 'should get the kairos job using get api from high rpm group' do
    args = {id: @account.id , partition: KairosWrapper::HIGH_RPM, webhook_params: {to_invoke: 'sandbox_destroy'}}
    result = KairosWrapper.get_job(args)
    expect(JSON[result.body].key?('schedule_time')).to be(true)
  end

  it 'should get the kairos job using get api from high rpm group when group name is wrongly provided' do
    args = {id: @account.id , partition: 'test_rpm', webhook_params: {to_invoke: 'sandbox_destroy'}}
    result = KairosWrapper.get_job(args)
    expect(JSON[result.body].key?('schedule_time')).to be(true)
  end

  it 'should get the kairos job using get api when partition is not set' do
    args = {id: @account.id , webhook_params: {to_invoke: 'sandbox_destroy'}}
    result = KairosWrapper.get_job(args)
    expect(JSON[result.body].key?('schedule_time')).to be(true)
  end

  it 'returns nil when mandatory param id is not passed in args' do
    args = {partition: KairosWrapper::LOW_RPM, webhook_params: {to_invoke: 'sandbox_destroy'}}
    result = KairosWrapper.get_job(args)
    expect(result).to be(nil)
  end

  it 'should throw error when we dont pass partition param in args' do
    allow(Rails.env).to receive(:staging?).and_return(true)
    args = {webhook_params: {to_invoke: 'sandbox_destroy'}}
    expect { KairosWrapper.get_job(args) }.to raise_error(RuntimeError)
  end

  it 'should enque wihout passing partition args throws error' do
    args = {method: "enque_job".freeze, id: @account.id, scheduled_time: (Time.zone.now + 2.days).iso8601, webhook_params: {account_id: @account.id , to_invoke: 'clear_account_data'}}
    allow(Rails.env).to receive(:staging?).and_return(true)
    expect { KairosWrapper.enque_job(args.deep_symbolize_keys) }.to raise_error(RuntimeError)
  end

  it 'should deque wihout passing partition args throws error' do
    args = {method: "enque_job".freeze, id: @account.id, scheduled_time: (Time.zone.now + 2.days).iso8601, webhook_params: {account_id: @account.id , to_invoke: 'clear_account_data'}}
    allow(Rails.env).to receive(:staging?).and_return(true)
    expect { KairosWrapper.deque_job(args.deep_symbolize_keys) }.to raise_error(RuntimeError)
  end

  it 'should enque in low group and delete from low group' do
    args = {method: "enque_job".freeze, id: @account.id, partition: KairosWrapper::LOW_RPM, scheduled_time: (Time.zone.now + 2.days).iso8601, webhook_params: {account_id: @account.id , to_invoke: 'clear_account_data'}}
    response = double
    allow_any_instance_of(KairosWrapper).to receive(:perform_schedule).and_return(response)
    expect(KairosWrapper.enque_job(args.deep_symbolize_keys)).to be_truthy
    allow_any_instance_of(KairosWrapper).to receive(:perform_schedule).and_return(response)
    expect { KairosWrapper.deque_job(args.deep_symbolize_keys) }.not_to raise_error
  end

  describe 'kairos migration' do
    let(:response) { double }
    let(:enque_args) do
      {
        method: "enque_job",
        id: @account.id,
        partition: KairosWrapper::LOW_RPM,
        scheduled_time: (Time.zone.now + 2.days).iso8601,
        webhook_params: { account_id: @account.id, to_invoke: 'clear_account_data' }
      }
    end
    let(:deque_args) do
      {
        method: "deque_job",
        id: @account.id,
        partition: KairosWrapper::LOW_RPM,
        webhook_params: { account_id: @account.id, to_invoke: 'clear_account_data' }
      }
    end

    before do
      allow_any_instance_of(KairosWrapper).to receive(:perform_schedule).and_return(response)
    end

    describe '#kairos_migration_stage' do
      context 'when pod is in migration region' do
        before do
          allow(PodConfig).to receive(:[]).and_call_original
          allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('ap-south-1')
        end

        context 'when migration is in progress' do
          before { allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::KAIROS_MIGRATION_STAGE).and_return('1') }

          it 'returns KAIROS_MIGRATION_IN_PROGRESS' do
            expect(KairosWrapper.send(:kairos_migration_stage)).to eq(KairosWrapper::KAIROS_MIGRATION_IN_PROGRESS)
          end
        end

        context 'when migration is completed' do
          before { allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::KAIROS_MIGRATION_STAGE).and_return('2') }

          it 'returns KAIROS_MIGRATION_COMPLETED' do
            expect(KairosWrapper.send(:kairos_migration_stage)).to eq(KairosWrapper::KAIROS_MIGRATION_COMPLETED)
          end
        end

        context 'when redis key does not exist' do
          before { allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::KAIROS_MIGRATION_STAGE).and_return(nil) }

          it 'returns KAIROS_MIGRATION_NOT_APPLICABLE' do
            expect(KairosWrapper.send(:kairos_migration_stage)).to eq(KairosWrapper::KAIROS_MIGRATION_NOT_APPLICABLE)
          end
        end
      end

      context 'when result is memoized via MemoizeUntil.min' do
        before do
          allow(PodConfig).to receive(:[]).and_call_original
          allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('ap-south-1')
          allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::KAIROS_MIGRATION_STAGE).and_return('1')
        end

        # Classification: High Importance
        # Type: Happy Path
        # Scenario: MemoizeUntil.min caches the result within the same minute window, avoiding repeated Redis reads
        it 'calls Redis only once within the same minute window' do
          3.times { KairosWrapper.send(:kairos_migration_stage) }
          expect(BaseRedis).to have_received(:get_key).with(Redis::RedisKeys::KAIROS_MIGRATION_STAGE).once
        end

        it 'delegates to MemoizeUntil.min with the correct key' do
          expect(MemoizeUntil).to receive(:min).with(:kairos_migration_stage).and_call_original
          KairosWrapper.send(:kairos_migration_stage)
        end

        it 'returns fresh value after cache is cleared' do
          KairosWrapper.send(:kairos_migration_stage)
          MemoizeUntil.clear_now_for('min', :kairos_migration_stage)
          allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::KAIROS_MIGRATION_STAGE).and_return('2')
          expect(KairosWrapper.send(:kairos_migration_stage)).to eq(KairosWrapper::KAIROS_MIGRATION_COMPLETED)
        end
      end

      context 'when pod is not in migration region' do
        before do
          allow(PodConfig).to receive(:[]).and_call_original
          allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('us-east-1')
        end

        it 'returns KAIROS_MIGRATION_NOT_APPLICABLE without checking redis' do
          expect(BaseRedis).not_to receive(:get_key).with(Redis::RedisKeys::KAIROS_MIGRATION_STAGE)
          expect(KairosWrapper.send(:kairos_migration_stage)).to eq(KairosWrapper::KAIROS_MIGRATION_NOT_APPLICABLE)
        end
      end
    end

    describe '#use_regional_config?' do
      before do
        allow(PodConfig).to receive(:[]).and_call_original
        allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('ap-south-1')
      end

      context 'when migration is in progress' do
        before { allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::KAIROS_MIGRATION_STAGE).and_return('1') }

        it 'returns true' do
          expect(KairosWrapper.send(:use_regional_config?)).to be(true)
        end
      end

      context 'when migration is completed' do
        before { allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::KAIROS_MIGRATION_STAGE).and_return('2') }

        it 'returns true' do
          expect(KairosWrapper.send(:use_regional_config?)).to be(true)
        end
      end

      context 'when migration key does not exist' do
        before { allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::KAIROS_MIGRATION_STAGE).and_return(nil) }

        it 'returns false' do
          expect(KairosWrapper.send(:use_regional_config?)).to be(false)
        end
      end

      context 'when pod is not in migration region' do
        before { allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('us-east-1') }

        it 'returns false' do
          expect(KairosWrapper.send(:use_regional_config?)).to be(false)
        end
      end
    end

    describe '#regional_config' do
      before do
        @args = { webhook_params: { to_invoke: 'clear_account_data' } }
      end

      it 'returns config with private_schedule_url, api_token, job_id and webhook_url' do
        config = KairosWrapper.send(:regional_config, @args)
        expect(config[:url]).to eq(KairosConfig['private_schedule_url'])
        expect(config[:job_id]).to eq(KairosConfig['jobs']['clear_account_data']['job_id'])
        expect(config[:webhook_url]).to eq(KairosConfig['jobs']['clear_account_data']['webhook_url'])
      end
    end

    describe '#enque_job with migration' do
      context 'when KAIROS_MIGRATION_STAGE is in progress in migration region' do
        before do
          allow(PodConfig).to receive(:[]).and_call_original
          allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('ap-south-1')
          allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::KAIROS_MIGRATION_STAGE).and_return('1')
        end

        it 'enqueues using regional kairos url' do
          urls = []
          allow_any_instance_of(KairosWrapper).to receive(:perform_schedule) do |_instance, config, *_rest|
            urls << config[:url]
            response
          end
          KairosWrapper.enque_job(enque_args)
          expect(urls.first).to include(KairosConfig['private_schedule_url'])
        end
      end

      context 'when KAIROS_MIGRATION_STAGE is completed in migration region' do
        before do
          allow(PodConfig).to receive(:[]).and_call_original
          allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('ap-southeast-2')
          allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::KAIROS_MIGRATION_STAGE).and_return('2')
        end

        it 'enqueues using regional kairos url' do
          urls = []
          allow_any_instance_of(KairosWrapper).to receive(:perform_schedule) do |_instance, config, *_rest|
            urls << config[:url]
            response
          end
          KairosWrapper.enque_job(enque_args)
          expect(urls.first).to include(KairosConfig['private_schedule_url'])
        end
      end

      context 'when KAIROS_MIGRATION_STAGE key does not exist' do
        before do
          allow(PodConfig).to receive(:[]).and_call_original
          allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('us-east-1')
        end

        it 'enqueues using global kairos url' do
          urls = []
          allow_any_instance_of(KairosWrapper).to receive(:perform_schedule) do |_instance, config, *_rest|
            urls << config[:url]
            response
          end
          KairosWrapper.enque_job(enque_args)
          expect(urls.first).to include(KairosConfig['schedule_url'])
        end
      end
    end

    describe '#deque_job with migration' do
      context 'when KAIROS_MIGRATION_STAGE is in progress in migration region' do
        before do
          allow(PodConfig).to receive(:[]).and_call_original
          allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('ap-south-1')
          allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::KAIROS_MIGRATION_STAGE).and_return('1')
        end

        it 'dequeues from both regional and global kairos' do
          urls = []
          allow_any_instance_of(KairosWrapper).to receive(:perform_schedule) do |_instance, config, *_rest|
            urls << config[:url]
            response
          end
          KairosWrapper.deque_job(deque_args)
          expect(urls.length).to eq(2)
          expect(urls.first).to include(KairosConfig['private_schedule_url'])
          expect(urls.second).to include(KairosConfig['schedule_url'])
        end
      end

      context 'when KAIROS_MIGRATION_STAGE is completed in migration region' do
        before do
          allow(PodConfig).to receive(:[]).and_call_original
          allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('eu-central-1')
          allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::KAIROS_MIGRATION_STAGE).and_return('2')
        end

        it 'dequeues from regional kairos only' do
          urls = []
          allow_any_instance_of(KairosWrapper).to receive(:perform_schedule) do |_instance, config, *_rest|
            urls << config[:url]
            response
          end
          KairosWrapper.deque_job(deque_args)
          expect(urls.length).to eq(1)
          expect(urls.first).to include(KairosConfig['private_schedule_url'])
        end
      end

      context 'when KAIROS_MIGRATION_STAGE key does not exist' do
        before do
          allow(PodConfig).to receive(:[]).and_call_original
          allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('us-east-1')
        end

        it 'dequeues from global kairos only' do
          urls = []
          allow_any_instance_of(KairosWrapper).to receive(:perform_schedule) do |_instance, config, *_rest|
            urls << config[:url]
            response
          end
          KairosWrapper.deque_job(deque_args)
          expect(urls.length).to eq(1)
          expect(urls.first).to include(KairosConfig['schedule_url'])
        end
      end

      context 'when pod is in migration region ap-southeast-2' do
        before do
          allow(PodConfig).to receive(:[]).and_call_original
          allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('ap-southeast-2')
          allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::KAIROS_MIGRATION_STAGE).and_return('1')
        end

        it 'dequeues from both regional and global kairos' do
          urls = []
          allow_any_instance_of(KairosWrapper).to receive(:perform_schedule) do |_instance, config, *_rest|
            urls << config[:url]
            response
          end
          KairosWrapper.deque_job(deque_args)
          expect(urls.length).to eq(2)
          expect(urls.first).to include(KairosConfig['private_schedule_url'])
          expect(urls.second).to include(KairosConfig['schedule_url'])
        end
      end
    end
  end

  describe '#enque_job invalid args' do
    context 'when args is empty' do
      before { @args = {} }
      it 'returns nil' do
        expect(KairosWrapper.enque_job(@args)).to be_nil
      end
    end

    context 'when id is nil' do
      before { @args = { scheduled_time: Time.zone.now.iso8601, webhook_params: { to_invoke: 'clear_account_data' } } }
      it 'returns nil' do
        expect(KairosWrapper.enque_job(@args)).to be_nil
      end
    end

    context 'when scheduled_time is nil' do
      before { @args = { id: @account.id, webhook_params: { to_invoke: 'clear_account_data' } } }
      it 'returns nil' do
        expect(KairosWrapper.enque_job(@args)).to be_nil
      end
    end

    context 'when both to_invoke and sqs queue_url are blank' do
      before { @args = { id: @account.id, scheduled_time: Time.zone.now.iso8601, webhook_params: {} } }

      it 'returns nil' do
        expect(KairosWrapper.enque_job(@args)).to be_nil
      end
    end
  end

  describe '#enque_job with sqs' do
    let(:response) { double }

    before do
      allow_any_instance_of(KairosWrapper).to receive(:perform_schedule).and_return(response)
      @args = {
        id: @account.id,
        partition: KairosWrapper::HIGH_RPM,
        scheduled_time: (Time.zone.now + 1.day).iso8601,
        sqs: { queue_url: 'https://sqs.example.com/queue' },
        webhook_params: {}
      }
    end

    it 'enqueues successfully with sqs queue_url' do
      expect { KairosWrapper.enque_job(@args) }.not_to raise_error
    end
  end

  describe '#enque_job with recurrence_data' do
    let(:response) { double }

    before do
      allow_any_instance_of(KairosWrapper).to receive(:perform_schedule).and_return(response)
      @args = {
        id: @account.id,
        partition: KairosWrapper::HIGH_RPM,
        scheduled_time: (Time.zone.now + 1.day).iso8601,
        webhook_params: { account_id: @account.id, to_invoke: 'clear_account_data' },
        recurrence_data: { 'recurrence' => { 'timezone' => 'UTC', 'rrule' => 'FREQ=DAILY' } }
      }
    end

    it 'enqueues successfully with recurrence_data' do
      expect { KairosWrapper.enque_job(@args) }.not_to raise_error
    end
  end

  describe '#enque_job with job_data' do
    let(:response) { double }

    before do
      allow_any_instance_of(KairosWrapper).to receive(:perform_schedule).and_return(response)
      @args = {
        id: @account.id,
        partition: KairosWrapper::LOW_RPM,
        scheduled_time: (Time.zone.now + 1.day).iso8601,
        webhook_params: { account_id: @account.id, to_invoke: 'clear_account_data' },
        job_data: { 'key' => 'value' }
      }
    end

    it 'enqueues successfully with job_data' do
      expect { KairosWrapper.enque_job(@args) }.not_to raise_error
    end
  end

  describe '#deque_job invalid args' do
    it 'returns nil when args is empty' do
      expect(KairosWrapper.deque_job({})).to be_nil
    end

    it 'returns nil when id is nil' do
      args = { webhook_params: { to_invoke: 'clear_account_data' } }
      expect(KairosWrapper.deque_job(args)).to be_nil
    end
  end

  describe '#get_job with migration' do
    let(:response) { double(body: { 'schedule_time' => Time.zone.now.iso8601 }.to_json, code: 200) }
    let(:get_job_args) { { id: @account.id, partition: KairosWrapper::HIGH_RPM, webhook_params: { to_invoke: 'sandbox_destroy' } } }
    let(:not_found_error) do
      error = RestClient::ResourceNotFound.new
      not_found_response = double('response', code: 404, body: 'Job does not exist')
      allow(error).to receive(:response).and_return(not_found_response)
      error
    end

    before do
      allow_any_instance_of(KairosWrapper).to receive(:perform_schedule).and_return(response)
      allow(PodConfig).to receive(:[]).and_call_original
    end

    context 'when KAIROS_MIGRATION_STAGE is in progress' do
      before do
        allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('ap-south-1')
        allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::KAIROS_MIGRATION_STAGE).and_return('1')
      end

      it 'fetches from global first and returns if found' do
        result = KairosWrapper.get_job(get_job_args)
        expect(result).to eq(response)
      end

      it 'falls back to regional when global fetch_job returns nil (job not found)' do
        call_count = 0
        allow(KairosWrapper).to receive(:perform_schedule) do |*_args|
          call_count += 1
          raise not_found_error if call_count == 1
          response
        end
        result = KairosWrapper.get_job(get_job_args)
        expect(result).to eq(response)
        expect(call_count).to eq(2)
      end

      it 'raises UnknownException when both global and regional fetch_job return nil' do
        allow(KairosWrapper).to receive(:perform_schedule).and_raise(not_found_error)
        expect { KairosWrapper.get_job(get_job_args) }.to raise_error(
          Kairos::Errors::UnknownException,
          /Job not found in both global and regional kairos - id: #{@account.id}/
        )
      end
    end

    context 'when KAIROS_MIGRATION_STAGE is completed' do
      before do
        allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('ap-south-1')
        allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::KAIROS_MIGRATION_STAGE).and_return('2')
      end

      it 'fetches from regional kairos only' do
        result = KairosWrapper.get_job(get_job_args)
        expect(result).to eq(response)
      end
    end

    context 'when KAIROS_MIGRATION_STAGE key does not exist' do
      before do
        allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('us-east-1')
      end

      it 'fetches from global kairos only' do
        result = KairosWrapper.get_job(get_job_args)
        expect(result).to eq(response)
      end
    end
  end

  describe '#global_config' do
    it 'returns config with schedule_url and token for enqueue' do
      args = { webhook_params: { to_invoke: 'clear_account_data' } }
      config = KairosWrapper.send(:global_config, args)
      expect(config[:url]).to eq(KairosConfig['schedule_url'])
      expect(config[:header][:service]).to eq(KairosConfig['token'])
      expect(config[:header][:'Content-Type']).to eq('application/json')
    end

    it 'returns config with schedule_url and token for dequeue' do
      args = { webhook_params: { to_invoke: 'clear_account_data' } }
      config = KairosWrapper.send(:global_config, args, :deque)
      expect(config[:url]).to eq(KairosConfig['schedule_url'])
      expect(config[:header][:service]).to eq(KairosConfig['token'])
    end

    it 'uses args job_id when webhook_params to_invoke is not present' do
      args = { job_id: 'MY_CUSTOM_JOB' }
      config = KairosWrapper.send(:global_config, args)
      expect(config[:job_id]).to eq('MY_CUSTOM_JOB')
      expect(config[:webhook_url]).to be_nil
    end
  end

  describe '#get_group_name' do
    let(:config_hash) { { group_low: 'low_group', group_high: 'high_group' } }

    it 'returns group_low for LOW_RPM partition' do
      args = { partition: KairosWrapper::LOW_RPM }
      expect(KairosWrapper.send(:get_group_name, config_hash, args)).to eq('low_group')
    end

    it 'returns group_high for HIGH_RPM partition' do
      args = { partition: KairosWrapper::HIGH_RPM }
      expect(KairosWrapper.send(:get_group_name, config_hash, args)).to eq('high_group')
    end

    it 'returns KairosConfig group for RECURRING partition' do
      args = { partition: KairosWrapper::RECURRING }
      expect(KairosWrapper.send(:get_group_name, config_hash, args)).to eq(KairosConfig['group'])
    end

    it 'defaults to group_high for unknown partition' do
      args = { partition: 'unknown_partition' }
      expect(KairosWrapper.send(:get_group_name, config_hash, args)).to eq('high_group')
    end

    it 'defaults to group_high when partition is nil' do
      args = {}
      expect(KairosWrapper.send(:get_group_name, config_hash, args)).to eq('high_group')
    end
  end

  describe '#get_job_id' do
    it 'returns account-scoped job_id when global is false' do
      result = KairosWrapper.send(:get_job_id, 'JOB', 123, false)
      expect(result).to eq("JOB_#{Account.current.id}_123")
    end

    it 'returns pod-scoped job_id when global is true' do
      result = KairosWrapper.send(:get_job_id, 'JOB', 123, true)
      expect(result).to eq("JOB_#{PodConfig['CURRENT_POD']}_123")
    end

    it 'defaults to account-scoped when global is not provided' do
      result = KairosWrapper.send(:get_job_id, 'JOB', 456)
      expect(result).to eq("JOB_#{Account.current.id}_456")
    end
  end

  describe '#get_webhook_param' do
    it 'builds webhook URL with params and digest' do
      args = { id: 42, webhook_params: { to_invoke: 'clear_account_data', account_id: 100 } }
      allow(Fdadmin::ApiCalls).to receive(:generate_kairos_md5_digest).and_return('abc123')
      result = KairosWrapper.send(:get_webhook_param, 'https://example.com/webhook', args)
      expect(result).to include('https://example.com/webhook?id=42&')
      expect(result).to include('to_invoke=clear_account_data&')
      expect(result).to include('account_id=100&')
      expect(result).to include('digest=abc123')
    end
  end

  describe '#handle_kairos_errors with BadRequest' do
    let(:test_wrapper) do
      Class.new do
        include KairosWrapper
        public :handle_kairos_errors
      end.new
    end

    before do
      allow(test_wrapper).to receive(:log_response)
      allow(NewRelic::Agent).to receive(:notice_error)
    end

    it 'parses JSON error body and raises mapped error class' do
      error = RestClient::BadRequest.new
      mock_response = double('response', body: Kairos::Errors::INVALID_GROUP)
      allow(error).to receive(:response).and_return(mock_response)
      expect do
        test_wrapper.handle_kairos_errors({}, {}) { raise error }
      end.to raise_error(Kairos::Errors::InvalidGroup)
    end

    it 'raises UnknownException for unrecognized BadRequest body' do
      error = RestClient::BadRequest.new
      mock_response = double('response', body: 'some unknown error')
      allow(error).to receive(:response).and_return(mock_response)
      expect do
        test_wrapper.handle_kairos_errors({}, {}) { raise error }
      end.to raise_error(Kairos::Errors::UnknownException)
    end

    it 'logs response and calls NewRelic on success' do
      config_hash = { job_id: 'J1', url: 'http://test' }
      args = { id: 1, method: 'test', global: false }
      expect(test_wrapper).to receive(:log_response).with(config_hash, args, 'result')
      test_wrapper.handle_kairos_errors(config_hash, args) { 'result' }
    end

    it 'returns the response on success' do
      allow(test_wrapper).to receive(:log_response).and_return('result')
      result = test_wrapper.handle_kairos_errors({ job_id: 'J1', url: 'http://test' }, { id: 1, global: false }) { 'result' }
      expect(result).to eq('result')
    end

    it 'returns nil without raising for ResourceNotFound' do
      not_found_error = RestClient::ResourceNotFound.new
      not_found_response = double('response', code: 404, body: 'Job does not exist')
      allow(not_found_error).to receive(:response).and_return(not_found_response)
      result = test_wrapper.handle_kairos_errors({}, {}) { raise not_found_error }
      expect(result).to be_nil
    end

    it 'logs the 404 response without notifying NewRelic for ResourceNotFound' do
      not_found_error = RestClient::ResourceNotFound.new
      not_found_response = double('response', code: 404, body: 'Job does not exist')
      allow(not_found_error).to receive(:response).and_return(not_found_response)
      expect(test_wrapper).to receive(:log_response).with({}, {}, not_found_response)
      expect(NewRelic::Agent).not_to receive(:notice_error)
      test_wrapper.handle_kairos_errors({}, {}) { raise not_found_error }
    end
  end

  describe '#get_error_class' do
    {
      Kairos::Errors::INVALID_GROUP => Kairos::Errors::InvalidGroup,
      Kairos::Errors::INVALID_BODY => Kairos::Errors::InvalidBody,
      Kairos::Errors::MISSING_GROUP_FIELD => Kairos::Errors::MissingGroupField,
      Kairos::Errors::MISSING_JOB_ID_FIELD => Kairos::Errors::MissingJobIdField,
      Kairos::Errors::MISSING_DATA_FIELD => Kairos::Errors::MissingDataField,
      Kairos::Errors::MISSING_SCHEDULED_TIME => Kairos::Errors::MissingScheduledTime,
      Kairos::Errors::EMPTY_WEBHOOK_OR_SQS_URL => Kairos::Errors::EmptyWebhookSqs,
      Kairos::Errors::REQUIRED_TIMEZONE => Kairos::Errors::RequiredTimeZone,
      Kairos::Errors::INVALID_TIMEZONE => Kairos::Errors::InvalidTimeZone,
      Kairos::Errors::INVALID_PATH => Kairos::Errors::InvalidPath,
      Kairos::Errors::INVALID_WEBHOOK_URL => Kairos::Errors::InvalidWebhookUrl,
      Kairos::Errors::UNKNOWN_SERVICE => Kairos::Errors::UnknownService,
      Kairos::Errors::CONNECTION_CLOSED => Kairos::Errors::ConnectionClosed,
      Kairos::Errors::BULK_API_LIMIT_EXCEEDED => Kairos::Errors::BulkApiLimitExceeded,
      Kairos::Errors::INVALID_SQS_URL => Kairos::Errors::InvalidSqsUrl,
      Kairos::Errors::MYSQL_CONNECTIVITY_ISSUE => Kairos::Errors::MysqlError,
      Kairos::Errors::NO_ROWS_FOUND => Kairos::Errors::EmptyRows
    }.each do |error_message, expected_class|
      it "maps '#{error_message}' to #{expected_class}" do
        result = KairosWrapper.send(:get_error_class, error_message)
        expect(result).to be_a(expected_class)
        expect(result.message).to eq(error_message)
      end
    end

    it 'maps unrecognized message to UnknownException' do
      result = KairosWrapper.send(:get_error_class, 'something unexpected')
      expect(result).to be_a(Kairos::Errors::UnknownException)
    end
  end

  # Test cases for the nil response fix in handle_kairos_errors
  describe '#handle_kairos_errors' do
    let(:config_hash) { {endpoint: 'test_endpoint'} }
    let(:args) { ['test_arg'] }
    let(:test_wrapper) do
      Class.new do
        include KairosWrapper
        # Make handle_kairos_errors public for testing
        public :handle_kairos_errors
      end.new
    end

    # Mock the required methods for testing
    before do
      allow(test_wrapper).to receive(:log_response)
      allow(NewRelic::Agent).to receive(:notice_error)
    end

    context 'when RestClient::ExceptionWithResponse with nil response is raised (THE BUG FIX)' do
      it 'should handle OpenTimeout with nil response gracefully' do
        open_timeout_error = RestClient::Exceptions::OpenTimeout.new('Timed out connecting to server')
        allow(open_timeout_error).to receive(:response).and_return(nil)
        expect do
          test_wrapper.handle_kairos_errors(config_hash, args) { raise open_timeout_error }
        end.to raise_error(Kairos::Errors::UnknownException) do |error|
          expect(error.message).to eq('Unknown error in Kairos response -  - RestClient::Exceptions::OpenTimeout - Timed out connecting to server')
        end
      end

      it 'should handle ReadTimeout with nil response gracefully' do
        read_timeout_error = RestClient::Exceptions::ReadTimeout.new('Timed out reading data from server')
        allow(read_timeout_error).to receive(:response).and_return(nil)
        expect do
          test_wrapper.handle_kairos_errors(config_hash, args) { raise read_timeout_error }
        end.to raise_error(Kairos::Errors::UnknownException) do |error|
          expect(error.message).to eq('Unknown error in Kairos response -  - RestClient::Exceptions::ReadTimeout - Timed out reading data from server')
        end
      end

      it 'should handle ExceptionWithResponse with response but nil body gracefully' do
        exception_error = RestClient::ExceptionWithResponse.new('Server error')
        mock_response = double('response', body: nil)
        allow(exception_error).to receive(:response).and_return(mock_response)
        expect do
          test_wrapper.handle_kairos_errors(config_hash, args) { raise exception_error }
        end.to raise_error(Kairos::Errors::UnknownException) do |error|
          expect(error.message).to eq('Unknown error in Kairos response -  - RestClient::ExceptionWithResponse - RestClient::ExceptionWithResponse')
        end
      end

      it 'should handle ExceptionWithResponse with response and body content gracefully' do
        exception_error = RestClient::ExceptionWithResponse.new('Server error')
        mock_response = double('response', body: '{"error": "Internal Server Error"}')
        allow(exception_error).to receive(:response).and_return(mock_response)
        expect do
          test_wrapper.handle_kairos_errors(config_hash, args) { raise exception_error }
        end.to raise_error(Kairos::Errors::UnknownException) do |error|
          expect(error.message).to eq('Unknown error in Kairos response - {"error": "Internal Server Error"} - RestClient::ExceptionWithResponse - RestClient::ExceptionWithResponse')
        end
      end
    end
  end
end
