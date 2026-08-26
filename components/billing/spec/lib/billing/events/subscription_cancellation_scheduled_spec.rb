# frozen_string_literal: true

require_relative '../../../spec_helper'

describe Billing::Events::SubscriptionCancellationScheduled do

  let(:cancellation) { Billing::Events::SubscriptionCancellationScheduled }

  before(:each) do
    ::Config.scheduled_subscription&.destroy
    @account.disable_sub_changes_scheduled_banner
  end

  it 'create cancellation request' do
    allow_any_instance_of(Subscription).to receive(:renewal_in?).and_return(false)
    allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
    allow_any_instance_of(Account).to receive(:active?).and_return(true)
    allow_any_instance_of(Billing::Helper::EventsHelper).to receive(:applicable_env?).and_return(true)
    params = ubx_subscription_object
    event = cancellation.new(params, {type: :SUBSCRIPTION_CANCELLATION_SCHEDULED})
    @account.subscription.reload
    event.pre_process
    event.execute
    event.adhoc_event_callback
    BaseRedis.remove_key(Itil::RedisKeys::SKIP_SUBSCRIPTION_SCHEDULE_EMAIL % {account_id: @account.id})
    expect_any_instance_of(AccountCancelMethods).to receive(:create_fd_churn_ticket).and_return(true)
    event.post_process
    @account.reload.cancellation_request.should be_present
    expect(@account.subscription.reload.non_renewing).to eq(true)
  end

  it 'should log in case of exception' do
    allow_any_instance_of(Subscription).to receive(:renewal_in?).and_return(true)
    allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
    exception = RestClient::ExceptionWithResponse.new(UbxEventsHelper::Response.new(400, 'Invalid Data'))
    allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_raise(exception)
    params = ubx_subscription_object
    event = cancellation.new(params, {})
    @account.subscription.reload
    event.pre_process
    event.execute
    event.post_process
  end

  it 'should not create cancellation request if skip email redis key is set' do
    allow_any_instance_of(Subscription).to receive(:renewal_in?).and_return(false)
    allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
    allow_any_instance_of(Account).to receive(:active?).and_return(true)
    allow_any_instance_of(Billing::Helper::EventsHelper).to receive(:applicable_env?).and_return(true)
    params = ubx_subscription_object
    event = cancellation.new(params, {})
    @account.subscription.reload
    event.pre_process
    BaseRedis.set_key(Itil::RedisKeys::SKIP_SUBSCRIPTION_SCHEDULE_EMAIL % {account_id: @account.id}, true)
    expect_any_instance_of(AccountCancelMethods).to_not receive(:create_fd_churn_ticket)
    event.execute
    event.post_process
    @account.reload.cancellation_request.should be_present
    expect(@account.subscription.reload.non_renewing).to eq(true)
    BaseRedis.remove_key(Itil::RedisKeys::SKIP_SUBSCRIPTION_SCHEDULE_EMAIL % {account_id: @account.id})
  end
end
