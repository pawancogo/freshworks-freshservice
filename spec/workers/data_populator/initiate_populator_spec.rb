# frozen_string_literal: true

require 'spec_helper'

describe DataPopulator::InitiatePopulator do
  setup :activate_authlogic

  it { is_expected.to be_retryable 0 }
  it { is_expected.to be_processed_in :data_populator }

  it 'should enqueue model worker based on count' do
    Sidekiq::Testing.fake! do
      prev_count = Sidekiq::Queues.jobs_by_queue['data_populator'].count
      GlobalSidekiqWorker.enqueue(DataPopulator::InitiatePopulator, {accounts: '1', data_model_name: 'user', count: 1000, func_name: 'user_admin', additional_info: {}})
      DataPopulator::InitiatePopulator.drain
      expect(Sidekiq::Queues.jobs_by_queue['data_populator'].count).to be_eql(prev_count + 10)
    end
  end

  context 'when count is less than 100' do
    it 'should enqueue model worker based on count' do
      Sidekiq::Testing.fake! do
        prev_count = Sidekiq::Queues.jobs_by_queue['data_populator'].count
        GlobalSidekiqWorker.enqueue(DataPopulator::InitiatePopulator, {accounts: '1', data_model_name: 'user', count: 40, func_name: 'user_admin', additional_info: {}})
        DataPopulator::InitiatePopulator.drain
        expect(Sidekiq::Queues.jobs_by_queue['data_populator'].count).to be_eql(prev_count + 1)
        expect(Sidekiq::Queues.jobs_by_queue['data_populator'].first['args'].first['batch_count']).to be_eql(40)
      end
    end
  end

  context 'when count is 150' do
    it 'should enqueue 2 jobs' do
      Sidekiq::Testing.fake! do
        prev_count = Sidekiq::Queues.jobs_by_queue['data_populator'].count
        GlobalSidekiqWorker.enqueue(DataPopulator::InitiatePopulator, {accounts: '1', data_model_name: 'user', count: 150, func_name: 'user_admin', additional_info: {}})
        DataPopulator::InitiatePopulator.drain
        expect(Sidekiq::Queues.jobs_by_queue['data_populator'].count).to be_eql(prev_count + 2)
        expect(Sidekiq::Queues.jobs_by_queue['data_populator'].first['args'].first['batch_count']).to be_eql(100)
        expect(Sidekiq::Queues.jobs_by_queue['data_populator'].last['args'].first['batch_count']).to be_eql(50)
      end
    end
  end
end
