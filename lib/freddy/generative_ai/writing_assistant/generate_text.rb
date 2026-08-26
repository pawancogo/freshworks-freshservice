# frozen_string_literal: true

module Freddy
  module GenerativeAi
    module WritingAssistant
      class GenerateText
        def initialize(params:, path:)
          @params = params.slice(:text, :context, :target_lang, :tone).with_indifferent_access
          @path = path
        end

        def call
          response = make_request
          if response.success?
            { data: { success: true }, status: :accepted }
          else
            { data: response.body, status: response.status }
          end
        end

        private

        def make_request
          VirtualAgent::FreddyProxy.new(
            request_method: :post,
            url: url,
            headers: headers,
            body: payload,
            handler_type: :freddy
          ).call
        end

        def headers
          {
            'authorization' => authorization,
            'Content-Type' => 'application/json',
            'x-request-id' => Thread.current[:message_uuid],
            'account-id' => Account.current.id
          }
        end

        def payload
          @params.deep_merge(context: { account_domain: Account.current.full_domain })
        end

        def url
          "#{MlServiceConfig[:freddy_advice][:base_path]}#{MlServiceConfig[:freddy_advice][@path]}"
        end

        def authorization
          "Bearer #{Freddy.jwt_token}"
        end
      end
    end
  end
end
