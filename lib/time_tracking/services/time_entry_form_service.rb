# frozen_string_literal: true

module TimeTracking
  module Services
    class TimeEntryFormService < ApplicationService
      include TimeTracking::Constants::TimeEntryForm

      attr_accessor :params, :options, :action

      def initialize(params: {}, options: {}, action:)
        @params = params
        @options = options
        @action = action
      end

      def call
        # 1. Pre-handle the request params and use Proxy and make the request to service.
        request_payload = request_transformer.new(request_body, options).call
        tt_response = TimeTracking::ProxyService.new(request_payload, request_path, method_name).perform
        tt_response = tt_response.present? ? JSON.parse(tt_response).deep_symbolize_keys : {}

        # 2. Post-handle the service response.
        response = response_transformer.new(tt_response, options).call

        # 3. Return the response to invoker.
        response
      end

      private

      def response_transformer
        TimeTracking::Transformers::TimeEntryForm::ResponseTransformer
      end

      def request_transformer
        TimeTracking::Transformers::TimeEntryForm::RequestTransformer
      end

      def request_api
        @request_api ||= TIME_ENTRY_FORM_REST_API[action]
      end

      def request_body
        %i(update).include?(action) ? params : {}
      end

      def request_path
        "#{TT_BASE_URI}/#{request_api[:rest_url]}"
      end

      def method_name
        request_api[:method]
      end
    end
  end
end
