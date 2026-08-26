# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe DevopsPlatform::Public::AccountService do
  it 'should queue worker for create, update and delete method' do
    count = DevopsPlatform::ManageAccount.jobs.size
    described_class.create
    described_class.update({ 'status': DevopsPlatform::Public::Constants::ACCOUNT_STATUS[:inactive] })
    described_class.delete
    expect(DevopsPlatform::ManageAccount.jobs.size).to eq(count + 3)
  end

  it 'should queue worker with correct args for create method' do
    expect(SidekiqWorker).to receive(:enqueue).with(DevopsPlatform::ManageAccount, { account_id: @account.id, operation: 'create', payload: { product_id: AppConfig['app_name'].downcase, product_account_id: account.id, product_domain: account.full_domain, status: account.subscription.state, plan: account.subscription.plan_name }, account_domain: @account.full_domain })
    described_class.create
  end

  it 'should queue worker with correct args for update method' do
    expect(SidekiqWorker).to receive(:enqueue).with(DevopsPlatform::ManageAccount, { account_id: @account.id, operation: 'update', payload: { 'status': DevopsPlatform::Public::Constants::ACCOUNT_STATUS[:inactive] }, account_domain: @account.full_domain })
    described_class.update({ 'status': DevopsPlatform::Public::Constants::ACCOUNT_STATUS[:inactive] })
  end

  it 'should queue worker with correct args for delete method' do
    expect(GlobalSidekiqWorker).to receive(:enqueue).with(DevopsPlatform::ManageAccount, { account_id: @account.id, operation: 'delete', payload: {}, account_domain: @account.full_domain })
    described_class.delete
  end
end
