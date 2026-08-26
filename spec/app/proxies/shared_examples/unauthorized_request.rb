# frozen_string_literal: true
# for HTTP status code: 401

shared_examples 'unauthorized_request' do
  context 'with invalid authorization' do
    it 'responds as Unauthorized' do
      stub_request(method, url)
        .to_return(status: 401, body: unauthorized_response)
      response = make_proxy_call(headers: invalid_headers)
      expect(response.status).to eq(401)
      expect(response.body).to include(unauthorized_response)
    end
  end
end
