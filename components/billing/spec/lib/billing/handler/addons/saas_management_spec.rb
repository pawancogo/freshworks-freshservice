# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Billing::Handler::Addons::SaasManagement do

  context 'When addon added' do
    it 'should update saas_limit in subscription if addon is added' do
      Billing::Handler::Addons::SaasManagement.call(addon: {id: 'saas_management', quantity: 10}, subscription: @account.subscription, options: {operation: :addition})
      assert_equal @account.subscription.saas_user_limit, 10
      assert_equal Subscription::Addon.find_by(name: 'SaaS Management').billing_quantity(@account.subscription), 10
    end

    it 'should update layout_customization in subscription if addon is added' do
      Billing::Handler::Addons::SaasManagement.call(addon: {id: 'layout_customization', quantity: 10}, subscription: @account.subscription, options: {operation: :addition})
      assert_equal Subscription::Addon.find_by(name: 'Layout Customization').billing_quantity(@account.subscription), 1
    end
  end
end
