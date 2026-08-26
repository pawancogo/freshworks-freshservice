# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Portal
      class Response
        def initialize(params, data: nil, error: nil, response_code: 200)
          @params = params.with_indifferent_access
          @data = data
          @error = error
          @response_code = response_code
        end

        def call
          ServiceBot::PortalResponseBlueprint.render_as_hash(self, view: success? ? :success : :failure)
        end

        attr_reader :data, :error, :response_code

        def success?
          response_code >= 200 && response_code < 300
        end

        def action_id
          @params[:action_id]
        end

        def context
          @params[:context] || {}
        end

        def metadata
          {
            request_id: request_id,
            conversation_id: conversation_id,
            trace_id: trace_id,
            version: "v1"
          }.compact
        end

        private

        def request_id
          @params.dig(:metadata, :request_id)
        end

        def conversation_id
          @params.dig(:metadata, :conversation_id)
        end

        def trace_id
          @params.dig(:metadata, :trace_id)
        end
      end
    end
  end
end
