# frozen_string_literal: true

require 'spec_helper'

RSpec.describe CentralBlueprint do

  describe 'JSON render' do

    it 'should render with routing key' do
      json = CentralBlueprint.render_as_hash(@account.subscription, { view: :v2, routing_key: 'subscription_update' })
      (json.keys).should include(:routing_key)
    end

    it 'should render without routing key' do
      json = CentralBlueprint.render_as_hash(@account.subscription, { view: :v2 })
      (json.keys).should_not include(:routing_key)
    end

    it 'should render with account_type as itsm when current account is set' do
      json = CentralBlueprint.render_as_hash({}, { view: :v2 })
      expect(json[:payload][:account_type]).to eq('itsm')
    end

    it 'should render with account_type as msp when current account is set', account_mode: :msp do
      json = CentralBlueprint.render_as_hash({}, { view: :v2 })
      expect(json[:payload][:account_type]).to eq('msp')
    end

    it 'should render with account_type information when account type is passed as param' do
      allow(Account).to receive(:current).and_return(nil)
      json = CentralBlueprint.render_as_hash({}, { view: :v2, account_type: 'freshservice_msp_test' })
      expect(json[:payload][:account_type]).to eq('freshservice_msp_test')
    end

    it 'should render freshid_account_id from Account.current when present' do
      json = CentralBlueprint.render_as_hash({}, { view: :v2 })
      expect(json[:freshid_account_id]).to eq(@account.freshid_account_id.to_s)
    end

    it 'should render freshid_account_id from options when Account.current is nil' do
      allow(Account).to receive(:current).and_return(nil)
      json = CentralBlueprint.render_as_hash({}, { view: :v2, freshid_account_id: '999888' })
      expect(json[:freshid_account_id]).to eq('999888')
    end

    it 'should include freshid_account_id in whaas view' do
      json = CentralBlueprint.render_as_hash({ payload: {}, payload_type: 'test' }, { view: :whaas })
      expect(json).to have_key(:freshid_account_id)
      expect(json[:freshid_account_id]).to eq(@account.freshid_account_id.to_s)
    end
  end
end
