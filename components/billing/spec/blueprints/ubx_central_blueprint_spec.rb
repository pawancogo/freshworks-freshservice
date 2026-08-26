# frozen_string_literal: true
require 'spec_helper'

describe UbxCentralBlueprint do

  it 'should render central_skeleton fields' do
    allow_any_instance_of(Account).to receive(:organisation).and_return(@account)
    allow_any_instance_of(Account).to receive(:org_uid).and_return(Faker::Number.number(digits: 18))
    allow(UbxCentralBlueprint).to receive(:access_token).and_return(SecureRandom.hex(64))
    allow_any_instance_of(Account).to receive(:freshid_account_id).and_return(Faker::Number.number(digits: 18))
    hash = UbxCentralBlueprint.render_as_hash(@account, view: :central_skeleton, misc: {})
    check_central_skeleton(hash)
  end

  it 'should render central_skeleton fields for staging account' do
    allow(Rails.env).to receive(:staging?).and_return true
    allow(UbxCentralBlueprint).to receive(:access_token).and_return(SecureRandom.hex(64))
    allow_any_instance_of(Account).to receive(:organisation).and_return(@account)
    allow_any_instance_of(Account).to receive(:org_uid).and_return(Faker::Number.number(digits: 18))
    allow(UbxCentralBlueprint).to receive(:access_token).and_return(SecureRandom.hex(64))
    allow_any_instance_of(Account).to receive(:freshid_account_id).and_return(Faker::Number.number(digits: 18))
    hash = UbxCentralBlueprint.render_as_hash(@account, view: :central_skeleton, misc: {ubx_pc_version: 1.0})
    expect(hash[:payload][:event_payload][:misc]).to eq({itam: {provider: 'freshservice', visible_as_plan: false}, ubx_pc_version: 1.0})
    check_central_skeleton(hash)
  end

  it 'should render central_skeleton fields for d42 staging account TC-61804203' do
    allow(Rails.env).to receive(:staging?).and_return true
    allow(UbxCentralBlueprint).to receive(:access_token).and_return(SecureRandom.hex(64))
    allow_any_instance_of(Account).to receive(:organisation).and_return(@account)
    allow_any_instance_of(Account).to receive(:org_uid).and_return(Faker::Number.number(digits: 18))
    allow(UbxCentralBlueprint).to receive(:access_token).and_return(SecureRandom.hex(64))
    allow(@account).to receive(:itam_powered_from_device42?).and_return(true)
    allow_any_instance_of(Account).to receive(:freshid_account_id).and_return(Faker::Number.number(digits: 18))
    hash = UbxCentralBlueprint.render_as_hash(@account, view: :central_skeleton, misc: {ubx_pc_version: 1.0})
    expect(hash[:payload][:event_payload][:misc]).to eq({itam: {provider: 'd42', visible_as_plan: true}, ubx_pc_version: 1.0})
    check_central_skeleton(hash)
  end

  it 'should render central_skeleton fields with x-access-key' do
    allow_any_instance_of(Account).to receive(:organisation).and_return(@account)
    allow_any_instance_of(Account).to receive(:org_uid).and_return(Faker::Number.number(digits: 18))
    allow(UbxCentralBlueprint).to receive(:access_token).and_return(SecureRandom.hex(64))
    allow_any_instance_of(Account).to receive(:freshid_account_id).and_return(Faker::Number.number(digits: 18))
    ConversionMetric.create({account_id: @account.id, first_referrer: 'http://help.co.in.com', country: 'INDIA'})
    hash = UbxCentralBlueprint.render_as_hash(@account.reload, view: :central_skeleton)
    expect(hash[:payload][:'x-access-key']).to be_present
    check_central_skeleton(hash)
  end

  def check_central_skeleton(hash)
    expect(hash[:id]).to eq(@account.id)
    expect(hash[:region]).to eq(PodConfig['CURRENT_REGION'])
    expect(hash[:routing_key]).to eq(nil)
    payload = hash[:payload]
    check_payload(payload)
    event_payload = payload[:event_payload]
    check_event_payload(event_payload)
    meta_data = event_payload[:meta_data]
    check_meta_data_payload(meta_data)
  end

  it 'should render central_skeleton for CB2.0 for plan_id' do
    @account.subscription.subscription_plan_id = 17
    @account.subscription.save
    allow(Rails.env).to receive(:staging?).and_return true
    allow(UbxCentralBlueprint).to receive(:access_token).and_return(SecureRandom.hex(64))
    allow_any_instance_of(Account).to receive(:organisation).and_return(@account)
    allow_any_instance_of(Account).to receive(:org_uid).and_return(Faker::Number.number(digits: 18))
    allow(UbxCentralBlueprint).to receive(:access_token).and_return(SecureRandom.hex(64))
    allow_any_instance_of(Account).to receive(:freshid_account_id).and_return(Faker::Number.number(digits: 18))
    hash = UbxCentralBlueprint.render_as_hash(@account, view: :central_skeleton, misc: {ubx_pc_version: 1.0})
    expect(hash[:payload][:event_payload][:misc]).to eq({itam: {provider:  'freshservice', visible_as_plan: false}, ubx_pc_version: 1.0})
    expect(hash[:payload][:event_payload][:plan_id]).to eq('businessteam_pro_usd_monthly')
  end

  context 'when ubx_meta_data sets misc[:itam] from itam_powered_from_device42?' do
    before do
      allow_any_instance_of(Account).to receive(:organisation).and_return(@account)
      allow_any_instance_of(Account).to receive(:org_uid).and_return(Faker::Number.number(digits: 18))
      allow(UbxCentralBlueprint).to receive(:access_token).and_return(SecureRandom.hex(64))
      allow(@account).to receive(:itam_powered_from_device42?).and_return(true)
      allow_any_instance_of(Account).to receive(:freshid_account_id).and_return(Faker::Number.number(digits: 18))
    end

    it 'sets misc[:itam] to itim_meta_data when itam_powered_from_device42? is true' do
      hash = UbxCentralBlueprint.render_as_hash(@account, view: :central_skeleton, misc: {})
      expect(hash[:payload][:event_payload][:misc][:itam]).to eq(
        provider: Ubx::Constants::ITIM,
        visible_as_plan: true
      )
    end

    it 'sets misc[:itam] to native_itam_meta_data when itam_powered_from_device42? is false' do
      allow(@account).to receive(:itam_powered_from_device42?).and_return(false)
      hash = UbxCentralBlueprint.render_as_hash(@account, view: :central_skeleton, misc: {})
      expect(hash[:payload][:event_payload][:misc][:itam]).to eq(
        provider: Ubx::Constants::FRESHSERVICE,
        visible_as_plan: false
      )
    end
  end

  def check_payload(payload)
    expect(payload[:event_type]).to eq(Ubx::Constants::EVENT_SUBSCRIPTION_CREATE)
    expect(payload[:vendor_name]).to eq(Ubx::Constants::VENDOR_NAME)
    expect(payload[:organisation_id]).to eq(@account.org_uid)
  end

  def check_event_payload(event_payload)
    expect(event_payload[:plan_id]).to eq("#{@account.subscription_from_cache.subscription_plan.canon_name}_#{Billing::Subscription::BILLING_PERIOD[@account.subscription_from_cache.renewal_period]}")
    expect(event_payload[:plan_quantity]).to eq(@account.subscription_from_cache.agent_limit ? @account.subscription_from_cache.agent_limit : Ubx::Constants::TRIAL_AGENT_COUNT_2023)
    check_event_customer_payload(event_payload)
  end

  def check_event_customer_payload(event_payload)
    expect(event_payload[:'customer[first_name]']).to eq(@account.admin_first_name)
    expect(event_payload[:'customer[last_name]']).to eq(@account.admin_last_name)
    expect(event_payload[:'customer[company]']).to eq(@account.name)
    expect(event_payload[:'customer[email]']).to eq(@account.invoice_emails.first)
  end

  def check_meta_data_payload(meta_data)
    expect(meta_data[:account_id]).to eql(@account.freshid_account_id.to_s)
    expect(meta_data[:external_id]).to eql(@account.id.to_s)
    expect(meta_data[:customer_key]).to eq("fservice.#{@account.id}")
  end
end
