# frozen_string_literal: true
require 'json'

module ServiceBot
  module Portal
    class MessagePayloadFactory
      def initialize(params: {}, template_name:, template_params: {}, mime_type:)
        @params = params
        @template_name = template_name.to_sym
        @template_params = template_params
        @mime_type = mime_type
      end

      def payload
        template_handler.build_payload
      end

      def template_handler
        ServiceBot::Portal::IntentHandlerRegistry.fetch(@template_name).new(@params, @template_params, mime_type: @mime_type)
      end
    end
  end
end
