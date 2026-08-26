# frozen_string_literal: true

module Cmdb
  module Channel
    module Device42
      class FreshidProxyController < Cmdb::ApplicationController
        include CommonConcern
        skip_before_action :build_object, :load_object
        before_action :fetch_fid_token, only: [:create, :update, :delete]
        before_action :init_org_domain

        def create
          begin
            response = create_fid_oidc_client
            @json_response = append_account_id(response)
            render '/json_response', status: response.status
          rescue => e
            Rails.logger.error("Exception occurred during FID app creation/registration, exception_message=#{e.message}, backtrace=#{e.backtrace.first(10)}")
            render_errors({})
          end
        end

        def update
          begin
            response = update_fid_oidc_client
            @json_response = append_account_id(response)
            render '/json_response', status: response.status
          rescue => e
            Rails.logger.error("Exception occurred during FID app updation, exception_message=#{e.message}, backtrace=#{e.backtrace.first(10)}")
            render_errors({})
          end
        end

        def delete
          begin
            response = delete_fid_oidc_client
            @json_response = response.body.to_json
            render '/json_response', status: response.status
          rescue => e
            Rails.logger.error("Exception occurred during FID app deletion, exception_message=#{e.message}, backtrace=#{e.backtrace.first(10)}")
            render_errors({})
          end
        end

        def get_org_url
          @json_response = { organisation_url: @org_domain.sub(%r{^https://}, '') }.to_json
          render '/json_response', status: :ok
        end

        private

        def generate_fid_token
          credentials = "#{FRESH_ID_V2_CONFIG[:client_id]}:#{FRESH_ID_V2_CONFIG[:client_secret]}"
          request = FreshidProxy.new(
            request_method: :post,
            url: "https://#{FRESH_ID_V2_CONFIG[:end_point]}/oauth/token",
            params: { grant_type: 'client_credentials' },
            headers: { 'Authorization' => "Basic #{Base64.strict_encode64(credentials)}" },
            handler_type: :freshid
          )
          request.call.body
        end

        def fetch_fid_token
          begin
            token_key = Redis::RedisKeys::FID_OAUTH_TOKEN % { account_id: Account.current.id, org_id: Account.current.organisation_from_cache.org_uid }
            if BaseRedis.key_exists?(token_key)
              @bearer_token = BaseRedis.get_key(token_key)
            else
              token_response = generate_fid_token
              @bearer_token = token_response['access_token']
              set_token_in_cache(token_key, @bearer_token)
            end
          rescue => e
            Rails.logger.error("Exception occurred when fetching token, exception_message=#{e.message}, backtrace=#{e.backtrace.first(10)}")
          end
        end

        def set_token_in_cache(token_key, bearer_token, ttl = 4.minutes.to_i)
          BaseRedis.set_key(token_key, bearer_token)
          BaseRedis.set_expiry(token_key, ttl)
        end

        def create_fid_oidc_client
          route = '/org/api/v2/oauth2/apps'
          http_request(:post, route, params[:freshid_proxy])
        end

        def update_fid_oidc_client
          route = "/org/api/v2/oauth2/apps/#{params['app_id']}"
          body = params[:freshid_proxy]
          http_request(:patch, route, body)
        end

        def delete_fid_oidc_client
          route = "/org/api/v2/oauth2/apps/#{params['app_id']}"
          http_request(:delete, route)
        end

        def http_request(method, route, body = nil)
          url = @org_domain + route
          FreshidProxy.new(
            request_method: method,
            url: url,
            headers: {
              'Authorization' => "Bearer #{@bearer_token}",
              'Content-Type' => 'application/json'
            },
            body: body ? body.to_json : nil, # Convert body to JSON if provided, otherwise nil
            handler_type: :freshid
          ).call
        end

        def init_org_domain
          @org_domain = "https://#{Account.current.organisation_domain}"
        end

        def append_account_id(response)
          response_body = response.body
          response_body['account_id'] = Account.current.id if response.status >= 200 && response.status <= 299
          response_body.to_json
        end
      end
    end
  end
end
