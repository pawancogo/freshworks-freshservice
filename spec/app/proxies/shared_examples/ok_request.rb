# frozen_string_literal: true
# for HTTP status code: 200

shared_examples 'ok_request' do
  context 'with valid_headers and valid_payload' do
    it 'responds as success' do
      stub_request(method, url)
        .to_return(status: 200, body: ok_response)
      response = make_proxy_call(headers: valid_headers, body: valid_payload)
      expect(response.status).to eq(200)
      expect(response.body).to include(ok_response)
    end
  end
end
