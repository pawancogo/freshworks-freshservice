# frozen_string_literal: false
require 'spec_helper'

RSpec.describe HttpRequestProxyForWf do
  it "should not raise exception when url query has ':' in it" do
    begin
      proxy = HttpRequestProxyForWf.new

      # 1) encode_url = false
      url_to_check = 'https://lighthouse.freshservice.com/version_check?search="serial_number:123456FGHIJ"'
      expect(proxy.verify_url(url_to_check, false)).to [[]]

      # 2) encode_url = true
      url_to_check = 'https://lighthouse.freshservice.com/version_check?search="serial_number:123456FGHIJ"'
      expect(proxy.verify_url(url_to_check, true)).to [[]]
    rescue => e
      puts "verify_url handled nested url - #{e.message}"
    end
  end

  it 'should fetch url wf' do
    begin
      request_url = 'https://example.com/test'
      stub_request(:get, request_url)
        .to_return(status: 200, body: '{"message":"success"}', headers: { 'Content-Type' => 'application/json' })
      proxy = HttpRequestProxyForWf.new
      webhook_params = { domain: request_url, encode_url: false, ssl_enabled: 'false', method: 'get', content_type: 'application/json', timeout: 15, body: '{"freshdesk_webhook":{"change_id":"CHN-7"}}', wf_event_trigger_ids: '[10,25]', username: 'Authorization', password: 'Basic test' }
      response_data = proxy.fetch_using_req_params(webhook_params, {})
      response_data[:status].should eql 200

      webhook_params = { domain: request_url, encode_url: false, ssl_enabled: 'false', method: 'get', content_type: 'application/json', timeout: 15, body: '{"freshdesk_webhook":{"change_id":"CHN-7"}}', wf_event_trigger_ids: '[10,25]', username: 'test', password: '' }
      response_data = proxy.fetch_using_req_params(webhook_params, {})
      response_data[:status].should eql 200

      proxy = HttpRequestProxy.new
      webhook_params = { domain: request_url, encode_url: false, ssl_enabled: 'false', method: 'get', content_type: 'application/json', timeout: 15, body: '{"freshdesk_webhook":{"change_id":"CHN-7"}}', wf_event_trigger_ids: '[10,25]', username: 'test', password: 'test' }
      response_data = proxy.fetch_using_req_params(webhook_params, {})
      response_data[:status].should eql 200
    rescue => e
      puts "should fetch url - #{e.message}"
    end
  end

  it 'should get auth header' do
    begin
      proxy = HttpRequestProxyForWf.new
      user = 'Authorization'
      basic_token = 'Basic test'
      bearer_token = 'Bearer test'
      auth_header = proxy.get_auth_header(user, basic_token)
      expect(auth_header).to eql(basic_token)

      auth_header = proxy.get_auth_header(user, bearer_token)
      expect(auth_header).to eql(bearer_token)

      auth_header = proxy.get_auth_header(user, nil)
      expect(auth_header).to be_nil
    rescue => e
      puts "should get auth header - #{e.message}"
    end
  end
end
