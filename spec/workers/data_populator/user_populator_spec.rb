# frozen_string_literal: true

require 'spec_helper'

describe DataPopulator::UserPopulator do
  setup :activate_authlogic

  it { is_expected.to be_retryable 0 }
  it { is_expected.to be_processed_in :data_populator }
  let(:worker) { described_class.new }

  it 'should enqueue model worker based on count' do
    Sidekiq::Testing.inline! do
      prev_count = Account.current.all_users.count
      SidekiqWorker.enqueue(DataPopulator::InitiatePopulator, request_params.merge(count: 10))
      DataPopulator::InitiatePopulator.drain
      expect(Account.current.all_users.count).to be_eql(prev_count + 10)
    end
  end

  context 'when func_name is user' do
    it 'populates user for each account' do
      expect { worker.perform(request_params) }.to change { User.count }.by(100)
    end
  end

  context 'when func_name is user_agent' do
    it 'populates agent for each user created' do
      expect { worker.perform(request_params.merge(func_name: 'user_agent')) }.to change { Agent.count }.by(100)
    end

    it 'populates user for each account' do
      expect { worker.perform(request_params.merge(func_name: 'user_agent')) }.to change { User.count }.by(100)
    end
  end

  context 'when func_name is user_account_admin' do
    it 'populates account_admin for each user created' do
      expect { worker.perform(request_params.merge(func_name: 'user_account_admin')) }.to change { Agent.count }.by(100)
    end

    it 'populates user for each account' do
      expect { worker.perform(request_params.merge(func_name: 'user_account_admin')) }.to change { User.count }.by(100)
    end
  end

  context 'when additional info is provided' do
    it 'populates user with additional info' do
      worker.perform(request_params.merge(additional_info: { mobile: '1234567890' }, batch_count: 5))
      expect(User.last.mobile).to eq('1234567890')
    end
  end

  def request_params
    {
      populator_id: 1234,
      count: 100,
      data_model_name: 'user',
      func_name: 'user',
      accounts: @account.id.to_s,
      batch_count: 100,
      additional_info: {}
    }
  end
end
