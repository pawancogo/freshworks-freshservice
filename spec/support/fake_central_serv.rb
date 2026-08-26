# frozen_string_literal: true

require 'sinatra/base'
class FakeCentralServ < Sinatra::Base
  post '/collector' do
    status 202
    headers 'Content-Type' => 'application/json'
    body ({
      'partition' => 0,
      'offset' => 1787103971,
      'service' => 'freshservice-v2-dev',
      'requestId' => request.env['HTTP_X_REQUEST_ID'],
      'topic' => 'central-freshservice-v2-dev-default-topic'
    }).to_json
  end
end
