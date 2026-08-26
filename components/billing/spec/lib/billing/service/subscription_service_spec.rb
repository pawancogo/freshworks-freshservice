# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Billing::Service::SubscriptionService do

  def create_config_hash
    agent_limit = 4
    @scheduled_changes = ubx_subscription_object({ plan_quantity: agent_limit }).deep_symbolize_keys.dig(:subscription)
    @config = Ubx::Constants::SUBSCRIPTION_CONFIG_ATTRS.each_with_object({}) do |(key, class_name), hash|
      hash[key] = Billing::Handler::Entities.const_get(class_name, false).send(key, @scheduled_changes)
    end
    @config[:request_type] = Ubx::Constants::SUBSCRIPTION_CHANGES
  end

  context 'When Service is called UBX API' do

    it 'should retrieve subscription' do
      stub_ubx_call
      response = described_class.retrieve_subscription
      response['subscription_id'].should eql 1
    end

    it 'should not retrieve subscription' do
      stub_ubx_call(401)
      described_class.retrieve_subscription
    end

    it 'should not retrieve subscription where there is an exception' do
      exception = RestClient::ExceptionWithResponse.new(RuntimeError)
      allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_raise(exception)
      expect { described_class.retrieve_subscription }.to raise_error(RuntimeError)
    end

    it 'should return retrieve scheduled changes' do
      stub_ubx_call(200, { subscription: { plan_id: 'enterprise_monthly' } })
      response = described_class.retrieve_scheduled_changes
      response[:plan_id].should eql 'enterprise_monthly'
    end

    it 'should update subscription' do
      stub_ubx_call
      response = described_class.update_subscription
      response.code.should eql 200
    end

    it 'should not update subscription when there is an exception' do
      exception = RestClient::ExceptionWithResponse.new(RuntimeError)
      allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_raise(exception)
      expect { described_class.update_subscription }.to raise_error(RuntimeError)
    end

    it 'should not remove addon when there is no addon in chargebee response' do
      addon_id = 'enterprise'
      stub_ubx_call(200, { 'subscription' => {} })
      response = described_class.remove_addon(addon_id)
      response.should be nil
    end

    it 'should remove addon when addon id is present in chargebee response' do
      addon_id = '500_packet_v3'
      rem_list_after_removal_addons = { "addons[id][0]" => "fr_project", "addons[quantity][0]" => 2, "addons[id][1]" => "enterprise", "addons[quantity][1]" => 2, "addons[unit_price][1]" => 200, :replace_addon_list => true }
      stub_ubx_call(200, { 'subscription' => {'addons' => [{ id: addon_id, quantity: 2, unit_price: 200 }, { id: 'fr_project', quantity: 2}, { id: 'enterprise', quantity: 2, unit_price: 200 } ]}})
      expect(Billing::Service::SubscriptionService).to receive(:update_subscription) do |arg|
        expect(arg).to be_eql rem_list_after_removal_addons
      end
      response = described_class.remove_addon(addon_id)
      response.should be true
    end

    it 'should return failed response for remove scheduled change or cancellation when there is no request type' do
      response = described_class.send(:remove_scheduled_change_or_cancellation)
      response.should be false
    end

    it 'should remove scheduled changes when request type is subscription changes' do
      config_hash = { name: Faker::Name.name, email: Faker::Internet.email, request_type: 'subscription_changes' }
      @account.create_subscription_change_request(config_hash)
      stub_ubx_call(200, { subscription: { plan_id: 'enterprise_monthly' } })
      response = described_class.send(:remove_scheduled_change_or_cancellation)
      response.should be true
    end

    it 'should schedule subscription cancellation TC-61804415' do
      @account = Account.first.make_current
      @account.subscription.active?
      @account.subscription.save(validate: false)
      stub_ubx_call
      response = described_class.schedule_cancellation
      response['subscription_id'].should eql 1
    end

    it 'should give renewal estimate' do
      stub_ubx_call
      response = described_class.renewal_estimate
      response[:subscription_id].should eql 1
    end

    it 'should not give renewal estimate' do
      stub_ubx_call(401)
      response = described_class.renewal_estimate
      response.should be false
    end

    it 'should update bundle details' do
      freshid_bundle_id = 1234
      stub_ubx_call
      response = described_class.update_bundle_details(freshid_bundle_id)
      JSON.parse(response.body)['subscription_id'].should eql 1
    end

    it 'should retrieve ubx_vendor_id' do
      vendor_id = Faker::Number.number(digits: 18)
      @account.clear_subscription_from_cache
      stub_ubx_call(200, {'vendor_id': vendor_id})
      ubx_subscription_id = Faker::Number.number(digits: 18)
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      response = described_class.ubx_vendor_id(@account)
      response.should eql vendor_id
    end

    it 'should return nil if ubx_subscription_id is not present'do
      ubx_subscription_id = nil
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      expect(Rails.logger).to receive(:tagged).with("FAILURE_UBX_SUBSCRIPTION_ID_IS_NIL_#{@account.id}").and_call_original
      expect(Rails.logger).to receive(:error).with("Ubx_subscription_id is not present for #{@account.id}")
      response = described_class.ubx_vendor_id(@account)
      response.should eql nil
    end

    it 'should raise exception when response form ubx for ubx_vendor_id fails' do
      ubx_subscription_id = Faker::Number.number(digits: 18)
      @account.clear_subscription_from_cache
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      exception = RestClient::ExceptionWithResponse.new()
      allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_raise(exception)
      expect(Rails.logger).to receive(:tagged).with("FETCHING_VENDOR_ID_FAILURE_#{@account.id}").and_call_original
      expect(Rails.logger).to receive(:error)
      expect { described_class.ubx_vendor_id(@account) }.to raise_error(exception.response)
    end

    context 'Switch currency' do
      it 'should switch currency' do
        @account.subscription.agent_limit = 10;
        @account.subscription.save
        stub_ubx_call(200, ubx_subscription_object(plan_quantity: @account.subscription.agent_limit).dig(:subscription))
        currency = 'USD'
        response = described_class.switch_currency(currency)
        response.code.should eql 200
        JSON.parse(response.body)['plan_quantity'].should eql @account.subscription.agent_limit
      end

      it 'should switch currency for cb2.0 plan ids' do
        @account.subscription.agent_limit = 10
        @account.subscription.subscription_plan_id = 17
        @account.subscription.save
        stub_ubx_call(200, ubx_subscription_object(plan_quantity: @account.subscription.agent_limit, plan_id: 'businessteam_pro_usd_monthly'))
        currency = 'USD'
        response = described_class.switch_currency(currency)
        response.code.should eql 200
        JSON.parse(response.body)['subscription']['plan_quantity'].should eql @account.subscription.agent_limit
      end

      it 'should switch currency with unified billing access key' do
        @account.subscription.agent_limit = 10;
        @account.subscription.save
        allow_any_instance_of(Account).to receive(:unified_billing_enabled?).and_return true
        stub_ubx_call(200, ubx_subscription_object(plan_quantity: @account.subscription.agent_limit).dig(:subscription))
        currency = 'USD'
        response = described_class.switch_currency(currency)
        response.code.should eql 200
        JSON.parse(response.body)['plan_quantity'].should eql @account.subscription.agent_limit
      end

      it 'should construct request data for switch currency' do
        plan_id = 'enterprise'
        addons = [{id: 'fr_project'}]
        stub_ubx_call(200, ubx_subscription_object({ addons: addons , plan_id: plan_id}))
        response = described_class.construct_request_data('EUR')
        response[:currency_code].should eql 'EUR'
        response[:plan_id].should eql plan_id
      end

      it 'should construct addons for switch currency' do
        data = {}
        addons = [{ id: '500_packet_v3', quantity: 2 }]
        described_class.send(:construct_addons, addons, data)
        data.should eq({ "addons[id][0]" => "500_packet_v3", "addons[quantity][0]" => 2 })
      end

      it 'should construct addon payload for switch currency' do
        addon_list = [{ id: '500_packet_v3', quantity: 2, unit_price: 200 }]
        result = described_class.send(:addon_payload, addon_list)
        result.should eq({ "addons[id][0]" => "500_packet_v3", "addons[quantity][0]" => 2, "addons[unit_price][0]" => 200 }.symbolize_keys)
      end

      it 'should return failed response from UBX when switch currency fails' do
        allow(Billing::Service::SubscriptionService).to receive(:construct_request_data).and_return({})
        exception = RestClient::ExceptionWithResponse.new(UbxEventsHelper::Response.new(400, 'Invalid Data'))
        allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_raise(exception)
        described_class.switch_currency('EUR').should eq(exception.response)
      end
    end
  end

  describe 'subscription model calls involving UBX' do
    before_all do
      @sub = Subscription.new
    end

    it 'should retrieve and update subscription' do
      allow(Billing::Service::SubscriptionService).to receive(:retrieve_subscription).and_return(ubx_subscription_object)
      allow(@sub).to receive(:auto_collection?).and_return(true)
      allow(@sub).to receive(:non_renewing).and_return(false)
      @sub.not_editable_plan?.should eql(false)
    end

    it 'should retrieve addon price' do
      addon_price = addon_list[:list].first[:addon][:price]
      allow(Billing::Service::AddonService).to receive(:addon_amount).and_return(addon_price)
      allow(@sub).to receive(:daypass_addon_id).and_return(@account.subscription.plan_name.downcase)
      price = @sub.retrieve_addon_price(:day_pass)
      price.should eql(addon_price / 100.0)
    end
  end
end
