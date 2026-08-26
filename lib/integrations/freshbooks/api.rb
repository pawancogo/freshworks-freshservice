# frozen_string_literal: true
module Integrations::Freshbooks::Api
  FRESHBOOKS_DOMAIN = 'https://api.freshbooks.com'
  RESPONSE_CODE =  [200, 201, 204]
  FRESHBOOKS_API = Psych.load_file("#{Rails.root}/config/integrations/freshbooks_api.yml").deep_symbolize_keys!

  def construct_params_for_http(method, options = {} )
    return bad_req unless validate_options(options)
    rest_url = FRESHBOOKS_API[method][:rest_url] % { businessId: options[:businessId], accountId: options[:accountId], time_entry_id: options[:time_entry_id], page: options[:page], per_page: options[:per_page] }
    field_data = {
      domain: FRESHBOOKS_DOMAIN,
      rest_url: rest_url,
      method: FRESHBOOKS_API[method][:method],
      oauth_token: options[:token],
    }
    field_data[:body] = options[:body].to_json unless options[:body].blank?
    # please leave out the Content Type from your header while making GET calls for Projects and Time Tracking.
    FRESHBOOKS_API[method][:content_type].nil? ? field_data.merge({ skip_content_type: true }) : field_data.merge({ content_type: FRESHBOOKS_API[method][:content_type] })
  end

  def make_rest_call(params)
    http_request_proxy = HttpRequestProxy.new
    res_data = http_request_proxy.fetch(params, nil)
    handle_response(res_data)
  end

  private

  def validate_options(options)
    options.each do |_k, v|
      return unless v.present?
    end
    true
  end

  def bad_req
    @response_data = {
      exception: true,
      error: 'Bad Request',
      res_code: '400'
    }
  end

  def valid_response?(response)
    !response[:text].casecmp("NULL").zero? if response[:text]
  end

  def handle_response(data)
    begin
      @response_data = { res_code: data[:status] }
      RESPONSE_CODE.include?(data[:status]) ? handle_success_res(data) : handle_error_res(data)
    rescue Exception => e
      @response_data[:exception] = true
      @response_data[:error] = 'Exception: Cannot process your request'
      Rails.logger.error "Exception: Cannot process your request. \n#{e.message}\n#{e.backtrace.join("\n\t")}"
    end
    return @response_data
  end

  def handle_success_res(data)
    @response_data[:exception] = false
    @response_data[:json_data] = valid_response?(data) ? JSON.parse(data[:text]) : []
  end

  def handle_error_res(data)
    error_data = valid_response?(data) ? JSON.parse(data[:text]) : {}
    @response_data[:error] = error_data.dig('response', 'errors')
    @response_data[:exception] = true
    Rails.logger.error "#{error_data.inspect} #{data.inspect}"
  end
end
