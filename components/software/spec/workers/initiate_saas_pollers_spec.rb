# frozen_string_literal: true
require_relative '../spec_helper'

describe Software::InitiateSaasPollers do
  include Redis::OthersRedis

  before do
    @account.reload
  end

  it 'should enqueue only 5 pollers when there are no pollers already running' do
    allow_any_instance_of(CloudAdapter::Sqs).to receive(:queue_attributes).and_return({ ApproximateNumberOfMessages: 25000 }.with_indifferent_access)
    allow_any_instance_of(Software::InitiateSaasPollers).to receive(:get_others_redis_scard).and_return(0)
    expect(GlobalSidekiqWorker).to receive(:enqueue).with(Software::SaasDataPoller, {}).exactly(5).times
    Software::InitiateSaasPollers.new.perform({})
  end

  it 'should enqueue only 2 pollers when there are 3 pollers already running' do
    allow_any_instance_of(CloudAdapter::Sqs).to receive(:queue_attributes).and_return({ ApproximateNumberOfMessages: 25000 }.with_indifferent_access)
    allow_any_instance_of(Software::InitiateSaasPollers).to receive(:get_others_redis_scard).and_return(3)
    expect(GlobalSidekiqWorker).to receive(:enqueue).with(Software::SaasDataPoller, {}).exactly(2).times
    Software::InitiateSaasPollers.new.perform({})
  end
end
