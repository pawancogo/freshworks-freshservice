# frozen_string_literal: true
require_relative '../../../spec_helper'

describe Billing::Events::SubscriptionCreated do

  it 'should update subscription_id, customer_id' do
    content = ubx_subscription_object
    subscription_id = Faker::Number.number(digits: 18).to_s
    customer_id = Faker::Number.number(digits: 15)
    content[:subscription][:id] = subscription_id
    content[:customer][:id] = customer_id
    handler = Billing::Events::SubscriptionCreated.new(content, {})
    allow_any_instance_of(Billing::Service::CustomerService).to receive(:update_customer).and_return(true)
    Sidekiq::Testing.fake! do
          handler.pre_process
          handler.execute
          assert Sidekiq::Queues.jobs_by_worker["Billing::UpdateBundleDetails"].size == 1
          handler.post_process
          Account.current.subscription.ubx_subscription_id.should eql subscription_id
          Account.current.subscription.customer_id.should eql customer_id
          Account.current.subscription.currency_name.should eql 'USD'
          Account.current.account_additional_settings.additional_settings[:auto_collection].should eql "on"
          assert Sidekiq::Queues.jobs_by_worker["Billing::ResyncWorker"].size == 1
        end
  end
end
