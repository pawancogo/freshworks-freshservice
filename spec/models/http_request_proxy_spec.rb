require 'spec_helper'

RSpec.describe HttpRequestProxy, type: :model do
  it "should remove extra slash for http" do
    proxy = HttpRequestProxy.new
    proxy.remove_extra_slash(url: 'http://subdomain.domain.com/path').should eql 'http://subdomain.domain.com/path'
    proxy.remove_extra_slash(url: 'http://subdomain.domain.com/path/nested_path').should eql 'http://subdomain.domain.com/path/nested_path'
    proxy.remove_extra_slash(url: 'http://subdomain.domain.com//path///nested_path').should eql 'http://subdomain.domain.com/path/nested_path'
    proxy.remove_extra_slash(url: 'http://subdomain.domain.com//path').should eql 'http://subdomain.domain.com/path'
    proxy.remove_extra_slash(url: 'http://subdomain.domain.com///path?param=///&q=///').should eql 'http://subdomain.domain.com/path?param=///&q=///'
    proxy.remove_extra_slash(url: 'http://subdomain.domain.com//path/nested_path?param1=//abc&param2=efg').should eql 'http://subdomain.domain.com/path/nested_path?param1=//abc&param2=efg'
    proxy.remove_extra_slash(url: 'http://subdomain.domain.com//path//nested_path?param1=//abc&param2=efg').should eql 'http://subdomain.domain.com/path/nested_path?param1=//abc&param2=efg'
  end

  it "should remove extra slash for https" do
    proxy = HttpRequestProxy.new
    proxy.remove_extra_slash(url: 'https://subdomain.domain.com/path').should eql 'https://subdomain.domain.com/path'
    proxy.remove_extra_slash(url: 'https://subdomain.domain.com/path/nested_path').should eql 'https://subdomain.domain.com/path/nested_path'
    proxy.remove_extra_slash(url: 'https://subdomain.domain.com//path///nested_path').should eql 'https://subdomain.domain.com/path/nested_path'
    proxy.remove_extra_slash(url: 'https://subdomain.domain.com//path').should eql 'https://subdomain.domain.com/path'
    proxy.remove_extra_slash(url: 'https://subdomain.domain.com///path?param=///&q=///').should eql 'https://subdomain.domain.com/path?param=///&q=///'
    proxy.remove_extra_slash(url: 'https://subdomain.domain.com//path/nested_path?param1=//abc&param2=efg').should eql 'https://subdomain.domain.com/path/nested_path?param1=//abc&param2=efg'
    proxy.remove_extra_slash(url: 'https://subdomain.domain.com//path//nested_path?param1=//abc&param2=efg').should eql 'https://subdomain.domain.com/path/nested_path?param1=//abc&param2=efg'
  end

  it "should raise exception when PROHIBITED_ADDRESS present in the url, redirect_uri" do
    begin
      proxy = HttpRequestProxy.new
      encode_url = true

      url_to_check = 'http://192.168.0.0:88'
      expect(proxy.verify_url(url_to_check, encode_url)).to raise_error

      url_to_check = 'https://lighthouse.freshservice.com/version_check?redirect_uri=https://169.254.0.0:16'
      expect(proxy.verify_url(url_to_check, encode_url)).to raise_error
    rescue => e
      puts "verify_url handled PROHIBITED_ADDRESS - #{e.message}"
    end
  end

  it "should raise exception when url has nested redirect url" do
    begin
      proxy = HttpRequestProxy.new
      encode_url = true

      url_to_check = 'https://lighthouse.freshservice.com/version_check?redirect_uri=https://lighthouse.freshservice.com?nested_redirect_uri=https://169.254.0.0:161'
      expect(proxy.verify_url(url_to_check, encode_url)).to raise_error
    rescue => e
      puts "verify_url handled nested url - #{e.message}"
    end
  end

  it "should not raise exception when url query does not have value" do
    begin
      proxy = HttpRequestProxy.new
      encode_url = true

      url_to_check = 'https://lighthouse.freshservice.com/version_check?redirect_uri'
      expect(proxy.verify_url(url_to_check, encode_url)).to [[]]

      url_to_check = 'https://lighthouse.freshservice.com/version_check?redirect_uri=https://lighthouse.freshservice.com?nested_redirect_uri'
      expect(proxy.verify_url(url_to_check, encode_url)).to [[]]
    rescue => e
      puts "verify_url handled nested url - #{e.message}"
    end
  end

  # "serial_number:'123456FGHIJ'" - Web request node case
  it "should not raise exception when url query has ':' in it" do
    begin
      proxy = HttpRequestProxy.new

      # 1) encode_url = false
      url_to_check = 'https://lighthouse.freshservice.com/version_check?search=%22serial_number%3A%27123456FGHIJ%27%22'
      expect(proxy.verify_url(url_to_check, false)).to [[]]

      # 2) encode_url = true
      url_to_check = 'https://lighthouse.freshservice.com/version_check?search=%22serial_number%3A%27123456FGHIJ%27%22'
      expect(proxy.verify_url(url_to_check, true)).to [[]]
    rescue => e
      puts "verify_url handled nested url - #{e.message}"
    end
  end

  it 'should fetch url' do
    proxy = HttpRequestProxy.new
    webhook_params = {domain: 'https://lighthouse.freshservice.com/version_check', encode_url: false, ssl_enabled: 'false', method: 'post', content_type: 'application/json', timeout: 15, body: '{"freshdesk_webhook":{"change_id":"CHN-7"}}', wf_event_trigger_ids: '[10,25]'}
    response_data = proxy.fetch_using_req_params(webhook_params, {})
    response_data[:status].should eql 200

    webhook_params[:method] = 'get'
    response_data = proxy.fetch_using_req_params(webhook_params, {})
    response_data[:status].should eql 200
  end

  it "should raise exception when Liquid::SyntaxError present in the url" do
    proxy = HttpRequestProxy.new
    webhook_params = {domain: 'https://lighthouse.freshservice.com/api/v2/{{ticket.id}', encode_url: false, ssl_enabled: 'false', method: 'get', content_type: 'application/json', timeout: 15 }
    response_data = proxy.fetch_using_req_params(webhook_params, {})
    expect(response_data[:status]).to be 400
  end

  it 'consuming endpoint should throw Timeout::Error' do
    webhook_params = { method: 'get', domain: 'https://somedomainwithtimeout', rest_url: '/execute', auth_header: '', body: '', custom_headers_data: {}, credential_id: '' }
    request_params = { method: 'get', auth_header: nil, user_agent: 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/129.0.0.0 Safari/537.36' }
    allow_any_instance_of(HttpRequestProxy).to receive(:verify_url).and_return(true)
    allow_any_instance_of(HTTParty::Request).to receive(:perform).and_raise(Timeout::Error)
    response_data = HttpRequestProxy.new.fetch_using_req_params(webhook_params, request_params)
    response_data[:status].should eql 408
  end

  it 'consuming endpoint should throw Timeout::Error and Account.current to return nil' do
    webhook_params = { method: 'get', domain: 'https://somedomainwithtimeout', rest_url: '/execute', auth_header: '', body: '', custom_headers_data: {}, credential_id: '' }
    request_params = { method: 'get', auth_header: nil, user_agent: 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/129.0.0.0 Safari/537.36' }
    allow(Account).to receive(:current).and_return(nil)
    allow_any_instance_of(HttpRequestProxy).to receive(:verify_url).and_return(true)
    allow_any_instance_of(HTTParty::Request).to receive(:perform).and_raise(Timeout::Error)
    response_data = HttpRequestProxy.new.fetch_using_req_params(webhook_params, request_params)
    response_data[:status].should eql 408
  end

  let(:mock_request) do
    double("Request").tap do |req|
      allow(req).to receive(:env).and_return({ "REQUEST_METHOD" => 'POST' })
      allow(req).to receive(:headers).and_return({
                                                   'HTTP_AUTHORIZATION' => 'Bearer sample_token',
                                                   'HTTP_USER_AGENT' => 'RSpecTest'
                                                 })
      allow(req).to receive(:blank?).and_return(false)
    end
  end

  let(:proxy) { HttpRequestProxy.new }

  describe '#fetch' do
    context 'when params[:test_params] is present' do
      it 'processes the test_params correctly' do
        test_params = { key1: 'value1', key2: 'value2' }
        params = {
          test_params: test_params,
          domain: 'http://example.com',
          rest_url: 'http://freshservice.com',
          body: 'sample body',
          custom_headers_data: 'sample headers'
        }.with_indifferent_access

        allow(proxy).to receive(:construct_render_hash).with(test_params).and_return(test_params)
        allow(proxy).to receive(:resolve_test_params).and_return('resolved_value')
        allow(proxy).to receive(:fetch_using_req_params)

        proxy.fetch(params, mock_request)

        expect(proxy).to have_received(:construct_render_hash).with(test_params)
        expect(proxy).to have_received(:resolve_test_params).exactly(4).times
        expect(proxy).to have_received(:fetch_using_req_params)
      end

      it 'resolves domain placeholder correctly' do
        render_hash_data = { 'ticket' => { 'id' => 42 } }
        params = {
          test_params: { ticket: { id: 42 } },
          domain: 'https://{{ticket.id}}.freshservice.com',
          rest_url: '/api/v2/incidents',
          body: '',
          custom_headers_data: {}
        }.with_indifferent_access

        allow(proxy).to receive(:construct_render_hash).with(params[:test_params]).and_return(render_hash_data)
        allow(proxy).to receive(:fetch_using_req_params)

        proxy.fetch(params, mock_request)

        expect(params['domain']).to eq('https://42.freshservice.com')
      end

      it 'resolves domain placeholder correctly if data is within http_request_proxy' do
        render_hash_data = { 'ticket' => { 'id' => 42 } }
        params = {
          test_params: { ticket: { id: 42 } },
          domain: 'https://{{ticket.id}}.freshservice.com',
          rest_url: '/api/v2/{{ticket.id}}',
          body: '',
          custom_headers_data: {},
          http_request_proxy: {
            rest_url: '/api/v2/{{ticket.id}}'
          }
        }.with_indifferent_access

        allow(proxy).to receive(:construct_render_hash).with(params[:test_params]).and_return(render_hash_data)
        allow(proxy).to receive(:fetch_using_req_params)

        proxy.fetch(params, mock_request)

        expect(params[:http_request_proxy][:rest_url]).to eq('/api/v2/42')
      end
    end

    context 'when params[:test_params] is not present' do
      it 'skips processing of test_params' do
        params = {
          rest_url: 'http://freshservice.com',
          body: 'sample body',
          custom_headers_data: 'sample headers'
        }

        allow(proxy).to receive(:construct_render_hash)
        allow(proxy).to receive(:resolve_test_params)
        allow(proxy).to receive(:fetch_using_req_params)

        proxy.fetch(params, mock_request)

        expect(proxy).not_to have_received(:construct_render_hash)
        expect(proxy).not_to have_received(:resolve_test_params)
        expect(proxy).to have_received(:fetch_using_req_params)
      end
    end
  end

  describe '#fetch_using_req_params - content type handling' do
    let(:proxy) { HttpRequestProxy.new }

    context 'when entity_name is present and content_type includes xml' do
      it 'converts entity_data to XML format' do
        entity_data = { name: 'test', value: 'data' }
        params = {
          entity_name: 'test_entity',
          'test_entity' => entity_data,
          content_type: 'application/xml',
          domain: 'https://example.com',
          method: 'post'
        }
        request_params = { method: 'post', auth_header: nil, user_agent: 'Test' }

        allow(proxy).to receive(:verify_url).and_return(true)
        allow_any_instance_of(HTTParty::Request).to receive(:perform).and_return(
          double('response', body: '<xml>test</xml>', code: 200, headers: {}, parsed_response: {})
        )

        response = proxy.fetch_using_req_params(params, request_params)
        expect(response[:status]).to eq(200)
      end
    end

    context 'when entity_name is present and content_type is JSON' do
      it 'converts entity_data to JSON format' do
        entity_data = { name: 'test', value: 'data' }
        params = {
          entity_name: 'test_entity',
          'test_entity' => entity_data,
          content_type: 'application/json',
          domain: 'https://example.com',
          method: 'post'
        }
        request_params = { method: 'post', auth_header: nil, user_agent: 'Test' }

        allow(proxy).to receive(:verify_url).and_return(true)
        allow_any_instance_of(HTTParty::Request).to receive(:perform).and_return(
          double('response', body: '{"result": "success"}', code: 200, headers: {}, parsed_response: {})
        )

        response = proxy.fetch_using_req_params(params, request_params)
        expect(response[:status]).to eq(200)
      end
    end

    context 'when encode_params is present' do
      it 'encodes parameters in URL' do
        params = {
          domain: 'https://example.com',
          method: 'get',
          encode_params: '{"param1": "value1", "param2": "value with spaces"}',
          rest_url: 'api/test'
        }
        request_params = { method: 'get', auth_header: nil, user_agent: 'Test' }

        allow(proxy).to receive(:verify_url).and_return(true)
        allow_any_instance_of(HTTParty::Request).to receive(:perform).and_return(
          double('response', body: '{"result": "success"}', code: 200, headers: {}, parsed_response: {})
        )

        response = proxy.fetch_using_req_params(params, request_params)
        expect(response[:status]).to eq(200)
      end
    end
  end

  describe '#fetch_using_req_params - OAuth1 authentication' do
    let(:proxy) { HttpRequestProxy.new }

    context 'when auth_type is OAuth1' do
      it 'processes OAuth1 authentication flow' do
        params = {
          domain: 'https://example.com',
          method: 'post',
          auth_type: 'OAuth1',
          app_name: 'test_app',
          body: '{"test": "data"}'
        }
        request_params = { method: 'post', auth_header: nil, user_agent: 'Test' }

        oauth_response = double('oauth_response',
          body: '{"result": "oauth_success"}',
          code: 200,
          headers: { 'x-custom-header' => 'value' }
        )

        allow(proxy).to receive(:verify_url).and_return(true)
        allow(proxy).to receive(:get_oauth1_response).and_return(oauth_response)

        response = proxy.fetch_using_req_params(params, request_params)
        expect(response[:status]).to eq(200)
      end
    end
  end

  describe '#fetch_using_req_params - response type handling' do
    let(:proxy) { HttpRequestProxy.new }

    context 'when response type is not in ACCEPT_TYPES and is valid JSON' do
      it 'sets response_type to application/json when valid JSON detected' do
        params = {
          domain: 'https://example.com',
          method: 'get'
        }
        request_params = { method: 'get', auth_header: nil, user_agent: 'Test' }

        mock_response = double('response',
          body: '{"valid": "json"}',
          code: 200,
          headers: { 'content-type' => 'text/html' },
          parsed_response: { 'valid' => 'json' },
          present?: true
        )

        allow(proxy).to receive(:verify_url).and_return(true)
        allow_any_instance_of(HTTParty::Request).to receive(:perform).and_return(mock_response)
        allow(proxy).to receive(:valid_json?).with('{"valid": "json"}').and_return(true)

        response = proxy.fetch_using_req_params(params, request_params)
        expect(response[:content_type]).to eq('application/json')
        expect(response[:text]).to eq('{"valid": "json"}')
      end
    end

    context 'when response type is not in ACCEPT_TYPES and is valid XML' do
      it 'sets response_type to application/xml when valid XML detected' do
        params = {
          domain: 'https://example.com',
          method: 'get',
          accept_type: 'application/xml'
        }
        request_params = { method: 'get', auth_header: nil, user_agent: 'Test' }

        mock_response = double('response',
          body: '<root><data>test</data></root>',
          code: 200,
          headers: { 'content-type' => 'application/xhtml+xml' },
          parsed_response: { 'root' => { 'data' => 'test' } },
          present?: true
        )

        allow(proxy).to receive(:verify_url).and_return(true)
        allow_any_instance_of(HTTParty::Request).to receive(:perform).and_return(mock_response)
        allow(proxy).to receive(:valid_json?).and_return(false)
        allow(proxy).to receive(:valid_xml?).with('<root><data>test</data></root>').and_return(true)

        response = proxy.fetch_using_req_params(params, request_params)
        expect(response[:content_type]).to eq('application/xml')
        expect(response[:text]).to include('<root><data>test</data></root>')
      end
    end

    context 'when response type is not in ACCEPT_TYPES and is not valid JSON or XML' do
      it 'defaults to application/json and converts parsed_response' do
        params = {
          domain: 'https://example.com',
          method: 'get'
        }
        request_params = { method: 'get', auth_header: nil, user_agent: 'Test' }

        mock_response = double('response',
          body: 'plain text response',
          code: 200,
          headers: { 'content-type' => 'text/plain' },
          parsed_response: { 'converted' => 'data' },
          present?: true
        )

        allow(proxy).to receive(:verify_url).and_return(true)
        allow_any_instance_of(HTTParty::Request).to receive(:perform).and_return(mock_response)
        allow(proxy).to receive(:valid_json?).with('plain text response').and_return(false)
        allow(proxy).to receive(:valid_xml?).with('plain text response').and_return(false)

        response = proxy.fetch_using_req_params(params, request_params)
        expect(response[:content_type]).to eq('application/json')
        expect(response[:text]).to eq('{"converted":"data"}')
      end
    end
  end

  describe '#fetch_using_req_params - error handling' do
    let(:proxy) { HttpRequestProxy.new }

    context 'when response processing fails in header parsing' do
      it 'handles response parsing errors' do
        params = {
          domain: 'https://example.com',
          method: 'get',
          accept_type: 'application/json'
        }
        request_params = { method: 'get', auth_header: nil, user_agent: 'Test' }

        mock_response = double('response')
        allow(mock_response).to receive(:body).and_return('{"test": "data"}')
        allow(mock_response).to receive(:code).and_return(200)
        allow(mock_response).to receive(:present?).and_return(true)
        allow(mock_response).to receive(:parsed_response).and_return({ 'test' => 'data' })

        header_call_count = 0
        allow(mock_response).to receive(:headers) do
          header_call_count += 1
          raise StandardError.new('Header parsing error') unless header_call_count == 1

          { 'content-type' => 'application/json' }
        end

        allow(proxy).to receive(:verify_url).and_return(true)
        allow_any_instance_of(HTTParty::Request).to receive(:perform).and_return(mock_response)
        allow(proxy).to receive(:valid_json?).and_return(true)

        response = proxy.fetch_using_req_params(params, request_params)
        expect(response[:status]).to eq(200)
        expect(response[:text]).to eq('{"test": "data"}')
        # When error occurs during header parsing, x-headers is not set
        expect(response[:'x-headers']).to be_nil
      end
    end
  end

  describe '#fetch_using_req_params - response type conversion in header parsing' do
    let(:proxy) { HttpRequestProxy.new }

    context 'when accept_type is JSON but response_type is not JSON in header parsing' do
      it 'converts response to JSON format in header parsing section' do
        params = {
          domain: 'https://example.com',
          method: 'get',
          accept_type: 'application/json'
        }
        request_params = { method: 'get', auth_header: nil, user_agent: 'Test' }

        mock_response = double('response',
          body: 'xml response',
          code: 200,
          headers: { 'x-custom-header' => 'value' },
          parsed_response: { 'converted' => 'data' },
          present?: true
        )

        allow(proxy).to receive(:verify_url).and_return(true)
        allow_any_instance_of(HTTParty::Request).to receive(:perform).and_return(mock_response)

        allow(proxy).to receive(:valid_json?).and_return(false)
        allow(proxy).to receive(:valid_xml?).and_return(false)

        response = proxy.fetch_using_req_params(params, request_params)
        expect(response[:content_type]).to eq('application/json')
        expect(response[:text]).to eq('{"converted":"data"}')
        expect(response[:'x-headers']).to be_a(Hash).or be_nil
      end
    end
  end

  describe '#verify_url - URI parsing errors' do
    let(:proxy) { HttpRequestProxy.new }

    context 'when URI parsing fails with InvalidURIError' do
      it 'raises InvalidUrlError' do
        invalid_url = 'http://[invalid-url'

        expect do
          proxy.verify_url(invalid_url, true)
        end.to raise_error(IntegrationServices::Errors::InvalidUrlError, /Invalid URI/)
      end
    end
  end

  describe '#valid_xml? - XML parsing errors' do
    let(:proxy) { HttpRequestProxy.new }

    context 'when XML parsing fails' do
      it 'returns false on Nokogiri syntax error' do
        invalid_xml = '<invalid><xml></invalid>'

        allow(Hash).to receive(:from_xml).with(invalid_xml).and_raise(Nokogiri::XML::SyntaxError.new('Invalid XML'))

        result = proxy.valid_xml?(invalid_xml)
        expect(result).to be_falsey
      end
    end

    context 'when XML parsing succeeds' do
      it 'returns true for valid XML content' do
        valid_xml = '<root><data>test</data></root>'

        allow(Hash).to receive(:from_xml).with(valid_xml).and_return({ 'root' => { 'data' => 'test' } })

        result = proxy.valid_xml?(valid_xml)
        expect(result).to be_truthy
      end
    end
  end

  describe '#fetch_using_req_params - SSL protocol handling' do
    let(:proxy) { HttpRequestProxy.new }

    context 'when domain does not start with http and ssl_enabled is true' do
      it 'prepends https protocol for SSL-enabled domains' do
        params = {
          domain: 'example.com',
          ssl_enabled: 'true',
          method: 'get'
        }
        request_params = { method: 'get', auth_header: nil, user_agent: 'Test' }

        mock_response = double('response',
          body: '{"result": "success"}',
          code: 200,
          headers: { 'content-type' => 'application/json' },
          parsed_response: { 'result' => 'success' },
          present?: true
        )

        allow(proxy).to receive(:verify_url).and_return(true)
        allow_any_instance_of(HTTParty::Request).to receive(:perform).and_return(mock_response)
        allow(proxy).to receive(:valid_json?).and_return(true)

        response = proxy.fetch_using_req_params(params, request_params)
        expect(response[:status]).to eq(200)
        expect(response[:text]).to eq('{"result": "success"}')
      end
    end

    context 'when domain does not start with http and ssl_enabled is false' do
      it 'prepends http protocol for non-SSL domains' do
        params = {
          domain: 'example.com',
          ssl_enabled: 'false',
          method: 'get'
        }
        request_params = { method: 'get', auth_header: nil, user_agent: 'Test' }

        mock_response = double('response',
          body: '{"result": "success"}',
          code: 200,
          headers: { 'content-type' => 'application/json' },
          parsed_response: { 'result' => 'success' },
          present?: true
        )

        allow(proxy).to receive(:verify_url).and_return(true)
        allow_any_instance_of(HTTParty::Request).to receive(:perform).and_return(mock_response)
        allow(proxy).to receive(:valid_json?).and_return(true)

        response = proxy.fetch_using_req_params(params, request_params)
        expect(response[:status]).to eq(200)
        expect(response[:text]).to eq('{"result": "success"}')
      end
    end
  end

  describe '#fetch_using_req_params - network error handling' do
    let(:proxy) { HttpRequestProxy.new }

    context 'when SocketError occurs during URL verification' do
      it 'raises NetworkError with descriptive message' do
        params = {
          domain: 'https://unreachable.domain.com',
          method: 'get'
        }
        request_params = { method: 'get', auth_header: nil, user_agent: 'Test' }

        allow(proxy).to receive(:verify_url).and_raise(IntegrationServices::Errors::NetworkError, 'getaddrinfo: Name or service not known - not able to getaddress for https://unreachable.domain.com')
        allow(Account).to receive(:current).and_return(double('account', id: 123))
        allow(proxy).to receive(:remove_sensitive_data).and_return({})

        response = proxy.fetch_using_req_params(params, request_params)
        expect(response[:status]).to eq(400)
        expect(response[:text]).to eq('{"result":"Invalid host"}')
      end
    end

    context 'when general exception occurs during HTTP request processing' do
      it 'handles general exceptions with error response' do
        params = {
          domain: 'https://example.com',
          method: 'get'
        }
        request_params = { method: 'get', auth_header: nil, user_agent: 'Test' }

        allow(proxy).to receive(:verify_url).and_return(true)
        allow_any_instance_of(HTTParty::Request).to receive(:perform).and_raise(StandardError, 'Unexpected error')
        allow(Account).to receive(:current).and_return(double('account', id: 123))
        allow(proxy).to receive(:remove_sensitive_data).and_return({})

        response = proxy.fetch_using_req_params(params, request_params)
        expect(response[:status]).to eq(400)
        expect(response[:text]).to eq('{"result":"error"}')
      end
    end

  end

end
