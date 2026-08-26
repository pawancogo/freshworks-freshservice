# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Billing::Handler::Addons::FreddyCopilot do

  context 'When addon added' do
    it 'should set the flag for freddy banner enabled key' do
      @account.subscription.state = 'active'
      @account.subscription.save(validate: false)
      Billing::Handler::Addons::FreddyCopilot.call(addon: {id: 'freddy_copilot', quantity: 1}, subscription: @account.subscription, options: {operation: :addition})
      expect(@account.redis_key_exists?(:freddy_banner)).to be_truthy
    end

    it 'should not the flag for freddy banner enabled key ' do
      @account.subscription.state = 'trial'
      @account.subscription.save(validate: false)
      Billing::Handler::Addons::FreddyCopilot.call(addon: {id: 'freddy_copilot', quantity: 1}, subscription: @account.subscription, options: {operation: :addition})
      expect(@account.redis_key_exists?(:freddy_banner)).to be_falsey
      expect(Subscription::Addon.find_by(name: 'Freddy Copilot').billing_quantity(@account.subscription)).to eq(nil)
    end
  end
end
