# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Billing::Service::CustomerService do

  context 'When Customer Service is called UBX API' do

    it 'should update charge addon' do
      stub_ubx_call(200, { success: true, customer: {}})
      current_account.subscription.customer_id = 1
      response = Billing::Service::CustomerService.new.update_customer_details
      response.code.should be 200
    end

  end
end
