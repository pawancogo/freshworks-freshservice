# frozen_string_literal: true

require_relative '../../../spec_helper'

describe Billing::Events::CustomerChanged do
  setup :activate_authlogic

  let(:customer_changed) { Billing::Events::CustomerChanged }

  it 'should update invoice emails from cb' do
    sample_email = Faker::Internet.email
    customer_changed.new(ubx_subscription_object({ customer: {email: sample_email } }), {}).post_process
    Account.current.reload.invoice_emails.should include(sample_email)
  end

  it 'should update auto collection info' do
    customer_changed.new(ubx_subscription_object({customer: { auto_collection: Billing::Constants::OFFLINE } }), {}).post_process
    expect(Account.current.reload.account_additional_settings.reload.additional_settings[:auto_collection]).to eq(Billing::Constants::OFFLINE)
  end

  it 'should turn off auto recharge for daypasses' do
    current_account.day_pass_config.auto_recharge = true
    current_account.day_pass_config.save!
    customer_changed.new(ubx_subscription_object({customer: { auto_collection: Billing::Constants::OFFLINE } }), {}).post_process
    expect(Account.current.reload.day_pass_config.auto_recharge).to eq(false)
  end

  it 'should not changed the auto_collection details if msg have same as previous' do
    Account.current.account_additional_settings.update_additional_settings(auto_collection: Billing::Constants::OFFLINE)
    current_account.day_pass_config.auto_recharge = true
    current_account.day_pass_config.save!
    customer_changed.new(ubx_subscription_object({customer: { auto_collection: Billing::Constants::ONLINE } }), {}).post_process
    expect(Account.current.reload.day_pass_config.auto_recharge).to eq(true)
    expect(Account.current.reload.account_additional_settings.additional_settings[:auto_collection]).to eq(Billing::Constants::ONLINE)
  end

  it 'should changed the auto_collection details if msg have different auto_collection details' do
    current_account = Account.current
    current_account.account_additional_settings.update_additional_settings(auto_collection: Billing::Constants::OFFLINE)
    current_account.day_pass_config.auto_recharge = true
    current_account.day_pass_config.save!
    expect(current_account.account_additional_settings).not_to receive(:update_additional_settings)
    customer_changed.new(ubx_subscription_object({customer: { auto_collection: Billing::Constants::OFFLINE } }), {}).post_process
  end
end
