# frozen_string_literal: true
module ServiceBot
  module Collaboration
    class FetchConversations
      include IntegrationServices::Services::Freshconnect::Auth

      def initialize(params)
        @account = Account.current
        @context = params[:context]
        @context_id = params[:context_id]
        @thread_id = params[:thread_id]
        @tool = params[:tool]
        @cursor = params[:next_cursor]
      end

      # https://confluence.freshworks.com/pages/viewpage.action?spaceKey=COL&title=API+Documentation#APIDocumentation-ThreadExternalReplies(Draft)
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
        "#{ServiceBot::Collaboration::Constants::COLLAB_THREADS}/#{@thread_id}#{ServiceBot::Collaboration::Constants::THREAD_EXTERNAL_REPLIES}"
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

      def query_params
        _query_params = {
          limit: ServiceBot::Collaboration::Constants::THREAD_EXTERNAL_REPLIES_MAX_LIMIT,
          act_as: 'user'
        }
        _query_params.merge!({ cursor: @cursor }) if @cursor.present?
        _query_params.merge!({ act_as: 'bot' }) if @tool.eql?(ServiceBot::Collaboration::Constants::SLACK_TOOL)
        _query_params
      end
    end
  end
end
