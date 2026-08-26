# frozen_string_literal: true
module Workato
  module Api
    include Constants

    def construct_params_for_http(method, options = {})
      host = WORKATO_REST_APIS[method][:webhook] ? Workato::WORKATO_CONFIG[:webhooks_host] : Workato::WORKATO_CONFIG[:host]
      path = WORKATO_REST_APIS[method][:rest_url]&.%(options) || Workato::WORKATO_CONFIG[:webhook_paths][method]
      path += WORKATO_REST_APIS[method][:filter_params].map { |param| "#{param}=#{options[param]}" if options[param].present? }.join('&') if WORKATO_REST_APIS[method][:filter_params].present?
      field_data = {
        username: options[:username],
        password: options[:password],
        oauth_token: Workato::WORKATO_CONFIG[:api_token],
        domain:  options[:domain] || host,
        rest_url: path,
        method: WORKATO_REST_APIS[method][:method],
        content_type: "application/json"
      }
      field_data[:body] = options[:body].to_json if options[:body].present?
      field_data
    end

    def make_rest_call(params, request = nil)
      res_data = @http_request_proxy.fetch(params, request)
      handle_workato_response(res_data)
    end

    def handle_workato_response(res_data)
      begin
        workato_data = { exception: false, error: '', json_data: [] }
        parsed_data = JSON.parse(res_data[:text])
        if res_data[:status].eql? 200
          workato_data[:json_data] = parsed_data.is_a?(Array) ? parsed_data.each(&:deep_symbolize_keys!) : parsed_data.try(:deep_symbolize_keys!)
        else
          if(parsed_data && (parsed_data["error"] || parsed_data["message"]))
            error_text = "Exception:" + (parsed_data["error"] || parsed_data["message"])
            workato_data[:error] = error_text
            workato_data[:json_data] = parsed_data
            Rails.logger.error "#{error_text.inspect} #{res_data.inspect}"
          end
        end
        return workato_data
      rescue Exception => e
        workato_data[:exception] = true
        workato_data[:error] = "Exception: Cannot process your request"
        Rails.logger.error "Exception: Cannot process your request. \n#{e.message}\n#{e.backtrace.join("\n\t")}"
        return workato_data
      end
    end
  end
end
