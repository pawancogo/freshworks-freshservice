# frozen_string_literal: true
# for HTTP status code: 403

shared_examples 'forbidden_request' do
  context 'with invalid privilege' do
    it 'responds as forbidden' do
      stub_request(method, url)
        .to_return(status: 403, body: forbidden_response)
      response = make_proxy_call(headers: invalid_headers)
      expect(response.status).to eq(403)
      expect(response.body).to include(forbidden_response)
    end
  end
end
