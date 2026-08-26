# frozen_string_literal: true
module ServiceBot
  module Collaboration
    class FilterUsers
      include IntegrationServices::Services::Freshconnect::Auth

      def initialize(params)
        @account = Account.current
        @search_term = params[:search_term]
        @tool = params[:tool]
      end

      def call
        http_call
      end

      private

      def http_call
        VirtualAgent::FreshconnectProxy.new(
          request_method: :get,
          url: url,
          headers: headers,
          params: query_params,
          handler_type: :freshconnect).call
      end

      def url
        ServiceBot::Collaboration::Constants::FILTER_USERS
      end

      def query_params
        {
          realms: @tool,
          search_term: @search_term
        }
      end

      def jwt_payload
        {
          product: ServiceBot::Collaboration::Constants::FRESHSERVICE,
          product_account_id: @account.id,
          exp: ServiceBot::Collaboration::Constants::EXPIRY_LIMIT.hour.from_now.to_i,
          is_server: true,
          user_email: User.current.email
        }
      end
    end
  end
end
