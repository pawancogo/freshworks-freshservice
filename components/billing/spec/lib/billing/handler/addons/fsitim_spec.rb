# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Billing::Handler::Addons::Fsitim do
  before do
    @account = Account.first
    @account.make_current
  end

  context 'When addon changed' do
    it 'sets subscription addons_changed to true' do
      subscription = @account.subscription
      described_class.call(
        addon: { id: 'fsitim', quantity: 1 },
        subscription: subscription,
        options: { operation: :addition }
      )
      expect(subscription.addons_changed).to be true
    end

    it 'calls safe_send(:push_to_central_v2) on the subscription' do
      subscription = @account.subscription
      expect(subscription).to receive(:safe_send).with(:push_to_central_v2)
      described_class.call(
        addon: { id: 'fsitim', quantity: 1 },
        subscription: subscription,
        options: {}
      )
    end
  end
end
