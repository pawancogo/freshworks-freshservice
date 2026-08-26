# frozen_string_literal: true
module Interstellar
  class Integration
    attr_reader :event

    def initialize(event: nil)
      @event = event&.to_sym
    end

    def push_subscription_data
      make_proxy_request(body: payload.to_json, params: {product: INTERSTELLAR_CONFIG['product']}, request_method: :post, headers: headers, url: INTERSTELLAR_CONFIG['contact_url'])
    end

    def push_custom_events_data(args)
      event_name = args.delete(:event_name) || INTERSTELLAR_CONFIG['custom_event_name']
      make_proxy_request(body: args.to_json, params: {product: INTERSTELLAR_CONFIG['product'], email: interstellar_email, event_name: event_name }, request_method: :post,
        headers: headers,
        url: INTERSTELLAR_CONFIG['contact_url'])
    end

    def fetch_customer_info
      begin
        response = make_proxy_request(
          body: { email:  URI::DEFAULT_PARSER.escape(current_account.admin_email) },
          params: nil,
          request_method: :post,
          headers: contact_info_headers,
          url: INTERSTELLAR_CONFIG['crm_lookup_url']
        )
        return unless response.status == 200 && response.body.present?
        parse_customer_info(response.body)
      rescue => e
        Rails.logger.error("Error in fetching customer info: account_id: #{current_account.id}, #{e.message} : #{e.backtrace}")
        nil
      end
    end

    def extract_segment_type(customer_info)
      source = customer_info&.dig('source')
      size_range = customer_info&.dig('company_size_range')
      return AccountConstants::ACCOUNT_SEGMENT_TYPES[:default] if source.blank? && size_range.blank?
      return AccountConstants::ACCOUNT_SEGMENT_TYPES[:non_smb] if AccountConstants::NON_SMB_ENRICHED_SOURCE.include?(source)
      return AccountConstants::ACCOUNT_SEGMENT_TYPES[:smb] if AccountConstants::SMB_ENRICHED_COMPANY_SIZE.include?(size_range)
      AccountConstants::ACCOUNT_SEGMENT_TYPES[:non_smb]
    end

    private

    def make_proxy_request(body:, params:, request_method:, headers:, url:)
      InterstellarProxy.new(
        body: body,
        params: params,
        request_method: request_method,
        headers: headers,
        url: url,
        handler_type: handler_type
      ).call
    end

    def headers
      {'x-api-key': INTERSTELLAR_CONFIG['access_key'], 'Content-Type': 'application/json'}
    end

    def contact_info_headers
      {'API-Token': INTERSTELLAR_CONFIG['crm_lookup_api_token'], 'Content-Type': 'application/json' }
    end

    def handler_type
      :interstellar
    end

    def payload
      PayloadBuilder.new(event).build_payload
    end

    def interstellar_email
      ERB::Util.url_encode(current_account.admin_email)
    end

    def current_account
      @current_account ||= Account.current
    end
    def parse_customer_info(response)
      { "email" => response["email"],
        "demo_scheduling_endpoints" => (response["email"] == "Unassigned") ? nil : parse_demo_scheduling_endpoints(response),
        "source" => response["FW_Enrichment_Source__c"],
        "company_size_range" => response["FW_Enriched_Company_Size_Range__c"]
      }
    end
    def parse_demo_scheduling_endpoints(response)
      endpoints = JSON.parse(response['calendly']).dig("calendly", "default")
      endpoints.map do |event_name, event_url|
        { event_url: event_url, event_name: event_name}
      end
    end
  end
end
