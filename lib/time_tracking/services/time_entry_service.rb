# frozen_string_literal: true

module TimeTracking
  module Services
    class TimeEntryService < ApplicationService
      include TimeTracking::Constants::TimeEntry

      attr_accessor :params, :parent_obj, :options, :action

      def initialize(params: {}, parent_obj: nil, options: {}, action:)
        @params = params
        @parent_obj = parent_obj
        @options = options
        @action = action
      end

      def call
        # 1. Pre-handle the request params and use Proxy and make the request to service.
        tt_response = TimeTracking::ProxyService.new(request_body, request_path, method_name).perform

        return if action.eql?(:destroy)

        tt_response = tt_response.present? ? JSON.parse(tt_response).deep_symbolize_keys : {}

        return tt_response if action.eql?(:meta) # for meta action, we don't need to transform the response.
        # 2. Post-handle the service response.
        response = response_transformer.new(tt_response, options).call

        # 3. Return the response to invoker.
        response
      end

      def api_call
        TimeTracking::ProxyService.new(options[:request_body], options[:request_path], options[:method_name], options).perform
      end

      private

      def request_transformer
        TimeTracking::Transformers::TimeEntry::RequestTransformer
      end

      def response_transformer
        TimeTracking::Transformers::TimeEntry::ResponseTransformer
      end

      def request_api
        @request_api ||= TIME_ENTRY_REST_API[action]
      end

      def options_hash
        { action: request_api[:req_payload] }
      end

      def request_body
        %i(create update).include?(action) ? request_transformer.new(params, parent_obj, options_hash).call : {}
      end

      def request_path
        rest_url = %i(create update show destroy).include?(action) ? base_request_path : list_request_path
        "#{TT_BASE_URI}/#{rest_url}"
      end

      def base_request_path
        request_api[:rest_url] % { id: params[:id] }
      end

      def list_request_path
        request_api[:rest_url] % {
          filter: filter_type_param,
          parent_workable_id: parent_obj.display_id,
          parent_workable_type: parent_obj.class.name,
          workspace_id: parent_obj.workspace_id,
          next_token: params[:next_token],
          prev_token: params[:prev_token],
          page_size: params[:per_page],
          executed_at: params[:executed_at],
          end_time: params[:end_time],
          ts_approval_id: params[:ts_approval_id]
        }
      end

      def filter_type_param
        return DEFAULT_PUBLIC_TIME_ENTRY_FILTER unless private_api?

        (params[:filter].present? && TIME_ENTRY_FILTERS.include?(params[:filter])) ? params[:filter] : DEFAULT_TIME_ENTRY_FILTER
      end

      def method_name
        request_api[:method]
      end
    end
  end
end
