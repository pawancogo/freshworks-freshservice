# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Billing::Service::AddonService do

  let(:quantity) { 5 }
  let(:addon_id) { 'enterprise' }
  let(:expected_addon_price) { 1800 }

  context 'When Addon Service is called UBX API' do

    it 'should invoice charge addon' do
      stub_ubx_call(200, { success: true})
      response = Billing::Service::AddonService.invoices_charge_addon(quantity, addon_id)
      response = JSON.parse(response.body)
      response['success'].should be true
    end

    it 'should raise exception when response form ubx for invoices_charge_addon fails' do
      allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_raise(StandardError)
      expect(Rails.logger).to receive(:error).with(/Exception occurred in invoices_charge_addon/).once
      quantity = 5
      expect { described_class.invoices_charge_addon(quantity, addon_id) }.to raise_error(StandardError)
    end

    it 'should return addon amount' do
      stub_ubx_call(200, addon_list({ "list": [
          {
            "addon": {
              "price": expected_addon_price
            }
          }
        ]
      }))
      addon_price = Billing::Service::AddonService.addon_amount(addon_id)
      addon_price.should eql expected_addon_price
    end

    it 'should raise exception retrieve_addons' do
      allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_raise(RestClient::ExceptionWithResponse)
      expect(Rails.logger).to receive(:error).at_least(:once)
      expect { described_class.send(:retrieve_addons, {}) }.to raise_error(nil)
    end

    it 'should retrieve_addons' do
      @account.subscription.unified_billing_enabled = true
      @account.subscription.save
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(OpenStruct.new( code: 200, body: {}.to_json ))
      expect(described_class.send(:retrieve_addons, {})).to eq({})
      @account.subscription.unified_billing_enabled = false
      @account.subscription.save
    end

    it 'should raise exception when response form ubx for addon_amount fails' do
      allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_raise(StandardError)
      expect(Rails.logger).to receive(:info).at_least(:once)
      expect { described_class.addon_amount(addon_id) }.to raise_error(StandardError)
    end

    it 'should return failed addon amount when retrieve addon is nil' do
      stub_ubx_call(200, nil)
      addon_price = Billing::Service::AddonService.addon_amount(addon_id)
      addon_price.should be false
    end
  end
end
