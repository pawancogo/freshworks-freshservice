# frozen_string_literal: true
# for HTTP status code: 400

shared_examples 'bad_request' do
  context 'with invalid request' do
    it 'responds as Bad Request' do
      stub_request(method, url)
        .to_return(status: 400, body: bad_request_response)
      response = make_proxy_call(headers: valid_headers, body: nil)
      expect(response.status).to eq(400)
      expect(response.body).to include(bad_request_response)
    end
  end
end
