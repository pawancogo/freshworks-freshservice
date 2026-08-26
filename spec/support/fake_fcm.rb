# frozen_string_literal: true

require 'sinatra/base'

class FakeFcm < Sinatra::Base
  # GET /api/v1/cert-management/certificates?custom_domain=...
  get '/api/v1/cert-management/certificates' do
    content_type :json
    status 200
    {
      custom_domain: params['custom_domain'],
      certificate: nil,
      certificate_requests: []
    }.to_json
  end

  # POST /api/v1/cert-management/certificates
  post '/api/v1/cert-management/certificates' do
    content_type :json
    status 200
    {
      custom_domain: JSON.parse(request.body.string)['custom_domain'],
      status: 'INITIATED'
    }.to_json
  end

  # DELETE /api/v1/cert-management/certificates?custom_domain=...
  delete '/api/v1/cert-management/certificates' do
    content_type :json
    status 200
    {
      custom_domain: params['custom_domain'],
      status: 'DETACHMENT_SUCCESS'
    }.to_json
  end

  # POST /api/v1/cert-management/domains/cname
  post '/api/v1/cert-management/domains/cname' do
    content_type :json
    status 200
    data = JSON.parse(request.body.string)
    {
      custom_domain: data['custom_domain'],
      cname_domain: "cname-#{data['custom_domain']}.example.com",
      region: data['region']
    }.to_json
  end

  # POST /api/v1/cert-management/domains/validate
  post '/api/v1/cert-management/domains/validate' do
    content_type :json
    status 200
    {
      validated: true,
      message: 'Domain validated successfully'
    }.to_json
  end
end
