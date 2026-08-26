# frozen_string_literal: true

module Cmdb
  module FreshidProxyHelper
    def construct_fid_app_req_response
      @app_name = Faker::App.name
      @app_description = Faker::Lorem.sentence
      @internet_url = Faker::Internet.url
      @scope = %w(openid email profile).sample
      @is_public_app = [true, false].sample
      {
        response: create_app_response,
        request: create_app_request
      }
    end

    def create_app_response
      {
        id: Faker::Number.number(digits: 24),
        name: @app_name,
        description: @app_description,
        redirect_uri: [
          @internet_url
        ],
        is_public_app: @is_public_app,
        client_id: Faker::Number.number(digits: 24),
        client_secret: Faker::Lorem.characters(number: 32),
        created_at: Time.now.iso8601,
        updated_at: Time.now.iso8601,
        created_by: Faker::Number.number(digits: 17),
        is_internal: [true, false].sample,
        scopes: [
          @scope
        ],
        account_id: Faker::Number.number(digits: 12)
      }
    end

    def create_app_request
      {
        params: {
          version: 'v2',
          format: :json,
          name: @app_name,
          description: @app_description,
          redirect_uri: [
            @internet_url
          ],
          scopes: [
            @scope
          ],
          is_public_app: @is_public_app,
          is_internal: [true, false].sample
        }
      }
    end

    def construct_fid_app_limit_exceeded_req_response
      @app_name = Faker::App.name
      @app_description = Faker::Lorem.sentence
      @internet_url = Faker::Internet.url
      @scope = %w(openid email profile).sample
      @is_public_app = [true, false].sample
      {
        response: app_limit_exceeded_response,
        request: {
          params: {
            version: 'v2',
            format: :json,
            name: @app_name,
            description: @app_description,
            redirect_uri: [
              @internet_url
            ],
            scopes: [
              @scope
            ],
            is_public_app: @is_public_app,
            is_internal: [true, false].sample
          }
        }
      }
    end

    def app_limit_exceeded_response
      {
        error: 'max_internal_apps_per_org_exceeded',
        count: 0,
        description: 'Max internal apps per organisation exceeded',
        details: [
          {
            '@type': 'INVALID_ARGUMENT',
            field_violations: [{ field: 'MAX_INTERNAL_APPS_PER_ORG_EXCEEDED' }]
          }
        ]
      }
    end

    def construct_req_for_delete
      {
        params: {
          version: 'v2'
        }
      }
    end

    def stub_req_resp_for_create
      # Stub FID http call
      @req_response = construct_fid_app_req_response
      stub_request(:post, 'https://sample.freshworks.com/org/api/v2/oauth2/apps')
        .with(
          headers: {
            'Authorization' => 'Bearer dummy.jwt.token',
            'Content-Type' => 'application/json'
          }
        )
        .to_return(
          status: 200,
          body: @req_response[:response].to_json,
          headers: { 'Content-Type' => 'application/json' }
        )
      @req_response
    end

    def stub_req_resp_for_update
      # Stub FID http call
      @req_response = construct_fid_app_req_response

      stub_request(:patch, "https://sample.freshworks.com/org/api/v2/oauth2/apps/#{@req_response[:response][:id]}")
        .with(
          headers: {
            'Authorization' => 'Bearer dummy.jwt.token',
            'Content-Type' => 'application/json'
          }
        )
        .to_return(
          status: 200,
          body: @req_response[:response].to_json,
          headers: { 'Content-Type' => 'application/json' }
        )
      @req_response
    end

    def stub_req_resp_for_delete
      # Stub FID http call
      @app_id = Faker::Number.number(digits: 24)
      stub_request(:delete, "https://sample.freshworks.com/org/api/v2/oauth2/apps/#{@app_id}")
        .with(
          headers: {
            'Authorization' => 'Bearer dummy.jwt.token',
            'Content-Type' => 'application/json'
          }
        )
        .to_return(
          status: 200,
          body: { status: true }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )
      @app_id
    end

    def stub_req_resp_for_create_exceeding_app_limit
      # Stub FID http call
      @req_response = construct_fid_app_limit_exceeded_req_response
      stub_request(:post, 'https://sample.freshworks.com/org/api/v2/oauth2/apps')
        .with(
          headers: {
            'Authorization' => 'Bearer dummy.jwt.token',
            'Content-Type' => 'application/json'
          }
        )
        .to_return(
          status: 400,
          body: @req_response[:response].to_json,
          headers: { 'Content-Type' => 'application/json' }
        )
      @req_response
    end
  end
end
