# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/billing/spec/support/ubx_events_helper.rb')

RSpec.describe Subscription::AddonMapping do
  include UbxEventsHelper
  let!(:base_class) { Subscription::AddonMapping.new }

  it 'should update addon quantity' do
    allow(subject).to receive(:subscription).and_return(@account.subscription)
    subject.quantity = Faker::Number.number(digits: 2)
    subject.save.should be true
  end

  it 'should create the addons on im reverse sync' do
    quantity_hash = {id: 'freshservice_sandbox_usd_monthly', '17': 2}.with_indifferent_access
    base_class.im_reverse_sync(:create, [16], { quantity_hash: quantity_hash, bulk_operation: true }.with_indifferent_access)
    expect(@account.subscription.addons.size).to eq(1)
    expect(@account.subscription.addons.first[:name]).to eq('Sandbox')
  end

  it 'should create the addons on im reverse sync with single operation' do
    option = {id: 'freddy_copiloit_freshservice_usd_monthly', quantity: 2, bulk_operation: false}
    freddy_copilot_addon_id = 35
    base_class.im_reverse_sync(:create, freddy_copilot_addon_id, option)
    expect(@account.subscription.addons.size).to eq(1)
    expect(@account.subscription.addons.first[:name]).to eq('Freddy Copilot')
  end

  it 'should delete the addons on im reverse sync' do
    quantity_hash = {id: 'freshservice_sandbox_usd_monthly', '17': 2}.with_indifferent_access
    base_class.im_reverse_sync('destroy', [17], { quantity_hash: quantity_hash, bulk_operation: true })
    expect(@account.subscription.addons.size).to eq(0)
  end

  it 'should update the addons for im sandbox account' do
    allow_any_instance_of(Account).to receive(:reverse_sync_for_im_sandbox_accounts?).and_return true
    freddy_addon = Subscription::Addon.where(name: 'Freddy Copilot')
    @account.subscription.subscription_addon_mappings.create({subscription_addon_id: freddy_addon.first.id, account_id: @account.id, subscription_id: @account.subscription.subscription_plan_id, quantity: 1})
    expect(@account.subscription.addons.size).to eq(1)
  end

  it 'should update the addons for im sandbox account' do
    allow_any_instance_of(Account).to receive(:reverse_sync_for_im_sandbox_accounts?).and_return true
    freddy_addon = Subscription::Addon.where(name: 'Freddy Copilot')
    addon_mapping = @account.subscription.subscription_addon_mappings.create({subscription_addon_id: freddy_addon.first.id, account_id: @account.id, subscription_id: @account.subscription.subscription_plan_id, quantity: 1})
    addon_mapping.destroy
    expect(@account.subscription.addons.size).to eq(0)
  end

  it 'should retrieve addon price from ubx' do
    stub_ubx_call(200, { subscription: {}, list: [{addon: { id: 'addon_id', quantity: 2, price: 200 }}]})
    expect(Subscription::Addon.retrieve_addon_price_from_ubx('day_passes')).to eq(2.0)
  end
end
