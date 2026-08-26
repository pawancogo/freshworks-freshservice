# frozen_string_literal: true

require 'sinatra/base'

class FakeStatusPageService < Sinatra::Base
  # External Incidents endpoint (multi-page)
  get '/api/channel/status/account/incidents' do
    json_response(200, 'external_incidents.json')
  end

  # External Maintenances endpoint (multi-page)
  get '/api/channel/status/account/maintenances' do
    json_response(200, 'external_maintenances.json')
  end

  post '/api/channel/status/pages' do
    content_type :json
    status 201
    {
      status_page: {
        account: {
          id: 223,
          product_account_id: 1,
          product_subdomain: 'localhost.freshservice-dev.com',
          state: 'active'
        },
        custom_domain: nil,
        domain: 'localhost.status.freshservice-dev.com',
        id: 100,
        name: 'Test Status Page',
        private: false
      }
    }.to_json
  end

  private

  def json_response(response_code, file_name)
    content_type :json
    status response_code
    File.open(File.dirname(__FILE__) + '/../fixtures/status_page/' + file_name, 'rb').read
  end
end
