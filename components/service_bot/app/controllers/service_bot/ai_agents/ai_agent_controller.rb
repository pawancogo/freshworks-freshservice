# frozen_string_literal: true

module ServiceBot
  module AiAgents
    class AiAgentController < ServiceBot::ApplicationController
      skip_before_action :check_privilege, :verify_authenticity_token, :validate_filter_params, :load_object, raise: false

      def index
        request_handler.execute
        return if response.content_type.blank?
        render body: response.body, content_type: response.content_type, status: response.status
      end

      private

      def request_handler
        @request_handler ||= ServiceBot::Services::A3RequestHandler.new(
          resource_scope: params[:resource_scope],
          resource_name: params[:resource_name],
          action: action_name,
          params: params,
          request: request,
          response: response
        )
      end
    end
  end
end
