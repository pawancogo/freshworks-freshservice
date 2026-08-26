require 'spec_helper'
describe Support::Integrations::HttpRequestProxyController do
  setup :activate_authlogic

  before_all do
    @account = create_test_account
    @user = add_new_user(@account, {active: 1})
  end

  before(:each) do
    log_in(@user)
    allow_any_instance_of(Support::Integrations::HttpRequestProxyController).to receive(:verify_domain).and_return(true)
  end

  it "should fetch data for a simple 3rd party API request" do
    post :fetch, params: {
      :method=>"post", 
      :domain=>"https://events.pagerduty.com", 
      :rest_url=>"generic/2010-04-15/create_event.json", 
      :content_type=>"application/json", 
      :body=>"{\"service_key\":\"e6073e9ce3bf471eadc48b7c4d865cff\",\"incident_key\":\"\",\"event_type\":\"trigger\",\"description\":\"fs to pd test ticket\",\"client\":\"Freshservice\",\"client_url\":\"https://localhost/helpdesk/tickets/114\",\"contexts\":[{\"type\":\"link\",\"href\":\"https://localhost/helpdesk/tickets/114\"}]}"
    }
    expect(response).to be_successful
    JSON.parse(response.body)["status"].should eql "success"
  end

  it "should not fetch data for a malformed url" do
    post :fetch, params: {
      :method=>"post", 
      :domain=>"https://events.pagerduty1.com"
    }
    expect(response).not_to be_successful
    JSON.parse(response.body)['result'].should eql 'Invalid host'
  end

  it 'should handle JS format error responses without template errors' do
    allow_any_instance_of(Support::Integrations::HttpRequestProxyController).to receive(:verify_domain).and_call_original
    post :fetch, params: { method: 'post', domain: 'https://invalid-domain-that-will-fail.com' }
    expect(response).to have_http_status(404)
    expect(response.body).to eq('Not Found')
    expect(response.content_type).to include('text/plain')
  end

  describe 'verify_domain' do
    let(:controller) { described_class.new }
    let(:mock_request) { double('request', protocol: 'https://') }

    # Remove the global verify_domain mock for these tests
    before(:each) do
      allow_any_instance_of(Support::Integrations::HttpRequestProxyController).to receive(:verify_domain).and_call_original
      allow(controller).to receive(:params).and_return(params)
      allow(controller).to receive(:request).and_return(mock_request)
      allow(controller).to receive(:current_account).and_return(@account)
      allow(controller).to receive(:render)
      allow(Rails.logger).to receive(:error)
      allow(NewRelic::Agent).to receive(:notice_error)
    end

    context 'when domain is whitelisted on first check' do
      let(:params) { { domain: 'https://whitelisted-domain.com' } }

      before do
        allow(controller).to receive(:is_value_in_set?).with('INTEGRATION_WHITELISTED_DOMAINS', 'whitelisted-domain.com').and_return(true)
      end

      it 'allows the request without checking main domain' do
        controller.send(:verify_domain)
        expect(controller).not_to have_received(:render)
        expect(Rails.logger).not_to have_received(:error)
      end
    end

    context 'when domain is not whitelisted on first check but main domain is whitelisted' do
      let(:params) { { domain: 'https://subdomain.whitelisted-main.com' } }

      before do
        allow(controller).to receive(:is_value_in_set?).with('INTEGRATION_WHITELISTED_DOMAINS', 'subdomain.whitelisted-main.com').and_return(false)
        allow(controller).to receive(:is_value_in_set?).with('INTEGRATION_WHITELISTED_DOMAINS', 'whitelisted-main.com').and_return(true)
      end

      it 'allows the request after checking main domain' do
        controller.send(:verify_domain)
        expect(controller).not_to have_received(:render)
        expect(Rails.logger).not_to have_received(:error)
      end
    end

    context 'when domain has no scheme' do
      let(:params) { { domain: 'api.example.com/path' } }

      before do
        allow(controller).to receive(:is_value_in_set?).with('INTEGRATION_WHITELISTED_DOMAINS', 'api.example.com').and_return(true)
      end

      it 'prepends request protocol and validates successfully' do
        controller.send(:verify_domain)
        expect(controller).not_to have_received(:render)
        expect(Rails.logger).not_to have_received(:error)
      end
    end

    context 'when domain is completely not whitelisted' do
      let(:params) { { domain: 'https://malicious-domain.com' } }

      before do
        allow(controller).to receive(:is_value_in_set?).with('INTEGRATION_WHITELISTED_DOMAINS', 'malicious-domain.com').and_return(false)
        allow(controller).to receive(:is_value_in_set?).with('INTEGRATION_WHITELISTED_DOMAINS', 'malicious-domain.com').and_return(false)
      end

      it 'logs error and renders 404' do
        controller.send(:verify_domain)
        expect(Rails.logger).to have_received(:error).with(/582bd05be5202a24d353d56978d95a8e10f48d6bWHITELIST malicious-domain.com is not in the whitelist for account id: #{@account.id}/)
        expect(controller).to have_received(:render).with(hash_including(status: :not_found))
      end
    end

    context 'when URI parsing raises an exception' do
      let(:params) { { domain: 'invalid::://malformed-url' } }

      it 'handles exception and renders 404' do
        controller.send(:verify_domain)
        expect(NewRelic::Agent).to have_received(:notice_error).with(
          kind_of(Exception),
          { custom_params: { account_id: @account.id, url: 'invalid::://malformed-url' } }
        )
        expect(controller).to have_received(:render).with(hash_including(status: :not_found))
      end
    end

    context 'when domain extraction with regex works correctly' do
      let(:params) { { domain: 'https://api.v2.service.example.com' } }

      before do
        allow(controller).to receive(:is_value_in_set?).with('INTEGRATION_WHITELISTED_DOMAINS', 'api.v2.service.example.com').and_return(false)
        allow(controller).to receive(:is_value_in_set?).with('INTEGRATION_WHITELISTED_DOMAINS', 'example.com').and_return(true)
      end

      it 'extracts main domain correctly and validates' do
        controller.send(:verify_domain)
        expect(controller).not_to have_received(:render)
        expect(Rails.logger).not_to have_received(:error)
      end
    end
  end
end
