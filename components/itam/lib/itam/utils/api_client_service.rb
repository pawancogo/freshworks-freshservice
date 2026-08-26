# frozen_string_literal: true
module Itam
  module Utils
    class ApiClientService
      def get(query_params, endpoint)
        url = build_url(endpoint, query_params: query_params)
        make_request({}, url, :GET)
      end

      def post(message_body, endpoint, headers = {})
        make_request(message_body, endpoint, :POST, headers)
      end

      def put(id, message_body, endpoint, headers = {})
        url = build_url(endpoint, id: id)
        make_request(message_body, url, :PUT, headers)
      end

      private

      def build_url(endpoint, query_params: nil, id: nil)
        url = id ? "#{endpoint}/#{id}/" : endpoint
        query_params.present? ? "#{url}?#{query_params.to_query}" : url
      end

      def make_request(payload, url, http_method, headers = {})
        response = Itam::AuthGateway::Device42Core::ProxyService.new(payload, url, http_method, headers).perform.body
        JSON.parse(response)
      rescue StandardError => e
        log_error(e, payload, url, http_method)
        {}
      end

      def log_error(error, payload, url, http_method)
        context = { account_id: Account.current.id, payload: payload, url: url, http_method: http_method }
        Rails.logger.error("D42 API Error: #{error.message} | Account: #{context[:account_id]} | #{error.backtrace.first}")
        NewRelic::Agent.notice_error(error, context.merge(custom_message: "D42 API call failed!"))
      end
    end
  end
end
