# frozen_string_literal: true

require 'sinatra/base'
class FakeEmailServ < Sinatra::Base
  post '/api/v1/antivirus/scan' do
    status 200
    headers 'Content-Type' => 'application/json'
    body ({
      'Status' => 'Success',
      'RequestId' => request.env['HTTP_X_REQUEST_ID'],
      'Results' => [
        {
          'FileName' => request&.params&.keys&.first || 'attachment.txt',
          'Result' => 'OK'
        }
      ]
    }).to_json
  end

=begin
In case need to check for cases where response of '/api/v1/antivirus/scan' to return virus found then refer below code snippet :

it 'sample case with virus found in attachment' do
   ...
   stub_request(:post, "https://mailservice.email-stag.com/api/v1/antivirus/scan").to_return(status: 200, body: { 'Status': 'Success', 'RequestId': '0f9e18f9-00f0-4173-842a-68feef754bfe', 'Results': [ { 'Details': 'Win.Test.EICAR_HDB-1', 'FileName': 'filename', 'Result': 'VIRUS_FOUND' } ] }, headers: {})
   ...
end

=end
end
