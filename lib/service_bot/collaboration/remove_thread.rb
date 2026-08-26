# frozen_string_literal: true
module ServiceBot
  module Collaboration
    class RemoveThread
      include IntegrationServices::Services::Freshconnect::Auth
      def initialize(params)
        @account = Account.current
        @thread_id = params[:thread_id]
        @context = params[:context]
        @context_id = params[:context_id]
      end

      def call
        http_call
      end

      private

      def http_call
        VirtualAgent::FreshconnectProxy.new(
          request_method: :delete,
          url: url,
          headers: headers,
          handler_type: :freshconnect).call
      end

      def url
        "#{ServiceBot::Collaboration::Constants::COLLAB_THREADS}/#{@thread_id}"
      end

      def jwt_payload
        {
          product: ServiceBot::Collaboration::Constants::FRESHSERVICE,
          product_account_id: @account.id,
          context_id: @context_id,
          context_type: @context.singularize,
          user_email: User.current.email,
          exp: ServiceBot::Collaboration::Constants::EXPIRY_LIMIT.hour.from_now.to_i,
          is_server: true
        }
      end
    end
  end
end
