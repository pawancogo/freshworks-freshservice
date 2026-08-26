# frozen_string_literal: true
require_relative '../../spec_helper'
require_relative('../../../../billing/spec/support/ubx_events_helper.rb')

describe Workato::AutoRecharge do
  include UbxEventsHelper

  def build_addon_config
    @account.addon_configurations.connector_app_config.first_or_initialize(
      non_recurring_addon: AddonConfigConstants::NON_RECURRING_ADDONS[:connector_app_tasks],
      auto_recharge_enabled: true,
      recharge_quantity: 3
    )
  end

  before_all do
    build_addon_config.save
    client = Workato::Client.new
    client.plan_update({renewal_period: 1, quantity: 1})
  end

  before(:each) do
    allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
  end

  describe '#calling auto recharge worker' do
    it 'should call perform to invoke charge addon calls' do
      stub_ubx_call(200, { success: true})
      described_class.new.perform({id: @account.addon_configurations.connector_app_config.first.id })
    end

    it 'should call perform and auto recharge fails when transaction limit exceeds ' do
      response_mock = instance_double('RestClient::Response', body: '{"error":"TRANSACTION_LIMIT_EXCEEDED", "message":"Daily limit of 4 transactions has been breached"}', code: 400)
      exception = RestClient::Exception.new(response_mock)
      allow_any_instance_of(Workato::Client).to receive(:task_usage).and_return({task_limit: 500 , task_count: 490, current_billing_period_end: (Time.zone.now + 1.day)})
      allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_raise(exception)
      described_class.new.perform({id: @account.addon_configurations.connector_app_config.first.id })
    end

    it 'should call perform and auto recharge fails when charge addon responds with 4xx other than limit error' do
      response_mock = instance_double('RestClient::Response', body: '{"error":"OTHER_EXCEPTION", "message":"Random exception"}', code: 400)
      exception = RestClient::Exception.new(response_mock)
      allow_any_instance_of(Workato::Client).to receive(:task_usage).and_return({task_limit: 500 , task_count: 490, current_billing_period_end: (Time.zone.now + 1.day)})
      allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_raise(exception)
      described_class.new.perform({id: @account.addon_configurations.connector_app_config.first.id })
    end

    it 'should call perform and auto recharge fails when charge addon responds with 5xx ' do
      allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_raise(StandardError)
      expect { described_class.new.perform({ id: @account.addon_configurations.connector_app_config.first.id }) }.to raise_error(StandardError)
    end

    it 'should call perform and auto recharge fails subscription is not active' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(false)
      described_class.new.perform({ id: @account.addon_configurations.connector_app_config.first.id })
    end
  end

  context 'when auto-collection is updated' do
    it 'should reset auto recharge config' do
      allow_any_instance_of(AccountAdditionalSettings).to receive(:previous_changes).and_return({
        updated_at: [Time.zone.now, Time.zone.now],
        additional_settings: [{auto_collection: 'on'}, {pmt_banner_enabled: true, auto_collection: 'off'}]
      })
      @account.account_additional_settings.update(additional_settings: { pmt_banner_enabled: true, auto_collection: 'off'})
    end

    it 'should not reset auto recharge config' do
      allow_any_instance_of(AccountAdditionalSettings).to receive(:previous_changes).and_return({
        updated_at: [Time.zone.now, Time.zone.now],
        additional_settings: nil
      })
      @account.account_additional_settings.update(additional_settings: { pmt_banner_enabled: true, auto_collection: 'off'})
    end
  end
end
