# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Billing::ResyncWorker do

  it 'Worker should call executor with necessary args' do
    allow_any_instance_of(Billing::Handler::Entities::Executor).to receive(:call).and_return(true)
    expect_any_instance_of(Billing::Handler::Entities::Executor).to receive(:call).at_least(:once)
    Sidekiq::Testing.inline! do
      SidekiqWorker.enqueue(Billing::ResyncWorker, { subscription: ubx_subscription_object, old_subscription: Psych.dump(Account.current.subscription) })
    end
  end

  it 'Worker should return without call executor if suspended account' do
    Account.current.subscription.state = 'suspended'
    Account.current.subscription.save
    allow_any_instance_of(Billing::Handler::Entities::Executor).to receive(:call).and_return(true)
    expect_any_instance_of(Billing::Handler::Entities::Executor).not_to receive(:call).at_least(0)
    Sidekiq::Testing.inline! do
      SidekiqWorker.enqueue(Billing::ResyncWorker, { subscription: ubx_subscription_object, old_subscription: Psych.dump(Account.current.subscription) })
    end
  end
end
