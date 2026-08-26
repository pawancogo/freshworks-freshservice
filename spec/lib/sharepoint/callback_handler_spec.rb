# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Sharepoint::CallbackHandler do
  DUMMY_TENANT_ID = 'a57f956d-cc76-43f0-a0e6-3b73248dd684'
  DUMMY_DOMAIN = "suryadavinci.sharepoint.com"
  DUMMY_SITES = {"@odata.context" => "https://graph.microsoft.com/v1.0/$metadata#sites",
   "value" =>
    [{"createdDateTime" => "2024-02-06T13:06:45Z",
      "id" =>
       "suryadavinci.sharepoint.com,68151cb7-4640-4b32-919e-0891f63260c0,358e1be5-0154-42bd-abb3-ec5e68789c80",
      "name" => "FSDataStore",
      "webUrl" => "https://suryadavinci.sharepoint.com/sites/FSDataStore",
      "displayName" => "FSDataStore",
      "isPersonalSite" => false,
      "siteCollection" => {"hostname" => DUMMY_DOMAIN },
      "root" => {}},
     {"createdDateTime" => "2024-02-01T09:54:41Z",
      "id" =>
       "suryadavinci.sharepoint.com,4babc724-b7e5-4d8d-a7a4-eaed0c3b20af,358e1be5-0154-42bd-abb3-ec5e68789c80",
      "name" => "Policies",
      "webUrl" => "https://suryadavinci.sharepoint.com/sites/Policies",
      "displayName" => "Policies",
      "isPersonalSite" => false,
      "siteCollection" => {"hostname" => DUMMY_DOMAIN},
      "root" => {}}].map(&:with_indifferent_access)
    }.with_indifferent_access
  def dummy_state
    @_dummy_state ||= { account_id: Account.current.id, state: 12345, request_host: "localhost.freshgenie.com", user_id: 1 }.with_indifferent_access
  end
  def stub_validator(value)
    allow(Sharepoint::CallbackValidator).to receive(:new).and_return(double('validator', valid?: value))
  end
  def stub_valid_state
    BaseRedis.set_key("SHAREPOINT_STATE_#{dummy_state[:state]}", dummy_state.to_json)
  end
  def remove_state
    BaseRedis.remove_key("SHAREPOINT_STATE_#{dummy_state[:state]}")
  end
  describe '#errors' do
    context 'when state token is expired' do
      it 'returns token_expired error' do
        remove_state
        handler = Sharepoint::CallbackHandler.new(params: { code: '0.AXEA2PtvIOIppEGaOyJJheqWQNGuEh', state: dummy_state[:state]})
        expect(handler.errors.full_messages).to eq(['sharepoint.token_expired'])
      end
    end
    context 'when account id in state is invalid' do
      it 'returns invalid token' do
        BaseRedis.set_key("SHAREPOINT_STATE_#{dummy_state[:state]}", { account_id: 'INVALID'}.to_json)
        handler = Sharepoint::CallbackHandler.new(params: { code: '0.AXEA2PtvIOIppEGaOyJJheqWQNGuEh', state: dummy_state[:state]})
        handler.call
        expect(handler.errors.full_messages).to eq(['sharepoint.token_invalid'])
      end
    end
  end
  describe '#redirect_url' do
    context 'when error is present' do
      it 'returns redirect url with error message' do
        stub_valid_state
        handler = Sharepoint::CallbackHandler.new(params: { code: '0.AXEA2PtvIOIppEGaOyJJheqWQNGuEh', state: dummy_state[:state] })
        allow(handler).to receive(:errors).and_return(Struct.new(:full_messages).new(['sharepoint.token_invalid']))
        expect(handler.redirect_url).to eq('https://localhost.freshgenie.com/a/admin/marketplace/gallery?err_msg=sharepoint.token_invalid')
      end
    end
    context 'when error is not present' do
      it 'returns redirect url with auth success message' do
        stub_valid_state
        handler = Sharepoint::CallbackHandler.new(params: { code: '0.AXEA2PtvIOIppEGaOyJJheqWQNGuEh', state: dummy_state[:state] })
        allow(handler).to receive(:errors).and_return([])
        expect(handler.redirect_url).to eq('https://localhost.freshgenie.com/a/admin/marketplace/gallery/rd/a/federated/sharepoint/edit?auth=success')
      end
    end
  end
  describe '#call' do
    context 'when state token is expired' do
      it 'returns nil' do
        remove_state
        handler = Sharepoint::CallbackHandler.new(params: { code: '0.AXEA2PtvIOIppEGaOyJJheqWQNGuEh', state: dummy_state[:state]})
        expect(handler.call).to eq(nil)
      end
    end
    context 'when validator returns invalid' do
      it 'returns false' do
        stub_valid_state
        handler = Sharepoint::CallbackHandler.new(params: { code: '0.AXEA2PtvIOIppEGaOyJJheqWQNGuEh', state: dummy_state[:state]})
        allow(handler).to receive(:tenant_id).and_return('dummy')
        stub_validator(false)
        expect(handler.call).to eq(false)
      end
    end
    context 'when validator returns true' do
      it 'calls create datasource' do
        params = { code: '0.AXEA2PtvIOIppEGaOyJJheqWQNGuEh', state: dummy_state[:state] }
        stub_valid_state
        stub_validator(true)
        sharepoint_connector_double = double('SharepointConnector', create_datasource: 'datasource created')
        allow(sharepoint_connector_double).to receive(:config_data=).with({"domain" => DUMMY_DOMAIN, "installed_by" => 1, "tenant_id" => DUMMY_TENANT_ID}).and_return(true)
        allow(Sharepoint::Connector).to receive(:new).and_return(sharepoint_connector_double)
        handler = Sharepoint::CallbackHandler.new(params: params)
        allow(handler).to receive(:tenant_id).and_return(DUMMY_TENANT_ID)
        allow(handler).to receive(:domain).and_return('suryadavinci.sharepoint.com')
        expect(handler.call).to eq('datasource created')
      end
    end
  end
  describe '#tenant_id' do
    context 'when valid request code is present' do
      it 'returns tenant_id from RefreshToken' do
        params = { code: '0.AXEA2PtvIOIppEGaOyJJheqWQNGuEh', state: dummy_state[:state] }
        stub_valid_state
        token_response = {access_token: "dummy.#{Base64.encode64({'tid' => DUMMY_TENANT_ID }.to_json)}.dummy"}.with_indifferent_access
        allow(Sharepoint::Api::RefreshToken).to receive(:new).with(params: params).and_return(double('RefreshToken', call: token_response))
        handler = Sharepoint::CallbackHandler.new(params: params)
        expect(handler.send(:tenant_id)).to eq(DUMMY_TENANT_ID)
      end
    end

    context 'when valid request code is not present' do
      it 'returns nil for tenant_id' do
        params = { state: dummy_state[:state] }
        stub_valid_state
        handler = Sharepoint::CallbackHandler.new(params: params)
        expect(handler.send(:tenant_id)).to be_nil
      end
    end
  end
  describe '#domain' do
    it 'returns the domain from the access token' do
      params = { code: '0.AXEA2PtvIOIppEGaOyJJheqWQNGuEh', state: dummy_state[:state] }
      stub_valid_state
      handler = Sharepoint::CallbackHandler.new(params: params)
      allow(handler).to receive(:sites).and_return(DUMMY_SITES[:value])
      expect(handler.send(:domain)).to eq('suryadavinci.sharepoint.com')
    end
  end
  describe '#sites' do
    it 'returns list of sites for the tenant' do
      params = { code: '0.AXEA2PtvIOIppEGaOyJJheqWQNGuEh', state: dummy_state[:state] }
      stub_valid_state
      handler = Sharepoint::CallbackHandler.new(params: params)
      allow(handler).to receive(:tenant_id).and_return(DUMMY_TENANT_ID)
      allow(Sharepoint::Api::Sites).to receive(:new).and_return(double('Sites', call: DUMMY_SITES))
      expect(handler.send(:sites)).to eq(DUMMY_SITES[:value])
    end
  end
end
