# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe DevopsPlatform::ManageAccount do

  before do
    allow_any_instance_of(DevopsPlatform::ProxyService).to receive(:perform).and_return(true)
  end

  let(:account_id) { @account.id }
  let(:account_domain) { @account.full_domain }

  it 'should queue worker with correct args' do
    account_id = 1
    operation = 'create'
    payload = { 'key': 'value' }
    args = { account_id: account_id, operation: operation, payload: payload, account_domain: account_domain }
    expect_any_instance_of(DevopsPlatform::AccountService).to receive(:initialize).with(account_id: account_id, operation: operation, payload: payload, account_domain: account_domain).and_call_original
    expect_any_instance_of(DevopsPlatform::ProxyService).to receive(:initialize).with(payload, DevopsPlatform::Constants::CHANNEL_URL + DevopsPlatform::Constants::ENDPOINTS[:manage_account], :POST, { account_id: account_id, account_domain: account_domain }).and_call_original
    DevopsPlatform::ManageAccount.new.perform(args)
  end

  it 'should queue a job with devops_platform queue' do
    expect(DevopsPlatform::ManageAccount.get_sidekiq_options['queue']).to eq(:devops_platform)
  end

  it 'should retry 3 times' do
    expect(DevopsPlatform::ManageAccount.get_sidekiq_options['retry']).to eq(3)
  end

  it 'should call DevopsPlatform::AccountService.call with correct params' do
    operation = 'create'
    payload = { 'key': 'value' }
    args = { account_id: account_id, operation: operation, payload: payload, account_domain: account_domain }
    expect_any_instance_of(DevopsPlatform::AccountService).to receive(:initialize).with(account_id: account_id, operation: operation, payload: payload, account_domain: account_domain).and_call_original
    expect_any_instance_of(DevopsPlatform::ProxyService).to receive(:initialize).with(payload, DevopsPlatform::Constants::CHANNEL_URL + DevopsPlatform::Constants::ENDPOINTS[:manage_account], :POST, { account_id: account_id, account_domain: account_domain }).and_call_original
    DevopsPlatform::ManageAccount.new.perform(args)
  end

  it 'should queue a DevopsPlatform::ManageAccount job with SidekiqWorker.enqueue' do
    count = DevopsPlatform::ManageAccount.jobs.size
    operation = 'create'
    payload = { 'key': 'value' }
    args = { account_id: account_id, operation: operation, payload: payload, account_domain: account_domain }
    SidekiqWorker.enqueue(DevopsPlatform::ManageAccount, args)
    expect(DevopsPlatform::ManageAccount.jobs.size).to eq(count + 1)
  end
end
