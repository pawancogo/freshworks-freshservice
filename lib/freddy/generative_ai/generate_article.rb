# frozen_string_literal: true

module Freddy
  module GenerativeAi
    class GenerateArticle
      SA_GENERATE_PATH = "api/v1/agent-assist/article/generate"

      delegate :success?, to: :call

      def initialize(params:)
        @params = params['articles_v2'].slice(:topic, :context, :target_lang).with_indifferent_access
      end

      def call
        @_response ||= begin
          VirtualAgent::FreddyProxy.new(
          request_method: :post,
          url: url,
          headers: headers,
          body: payload,
          handler_type: :freddy).call
        end
      end

      def body
        call.body.slice(:request_id)
      end

      private

      def headers
        {
          'authorization' => authorization,
          'Content-Type' => 'application/json',
          'x-request-id' => Thread.current[:message_uuid],
          'account-id' => Account.current.id
        }
      end

      def url
        "#{MlServiceConfig[:freddy_advice][:base_path]}#{SA_GENERATE_PATH}"
      end

      def payload
        @params.deep_merge(context: { account_domain: Account.current.full_domain })
      end

      def authorization
        "Bearer #{Freddy.jwt_token}"
      end
    end
  end
end
