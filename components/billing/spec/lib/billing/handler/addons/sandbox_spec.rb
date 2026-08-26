# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Billing::Handler::Addons::Sandbox do

  context 'sandbox addon' do

    it 'should not raise log exception' do
      expect(Rails.logger).to receive(:info).at_least(:once)
      described_class.call(addon: {id: "sandbox", quantity: 2, unit_price: 200}, subscription: @account.subscription, options: {operation: :removal})
    end
  end
end
