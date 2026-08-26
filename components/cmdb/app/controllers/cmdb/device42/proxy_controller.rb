# frozen_string_literal: true
module Cmdb
  module Device42
    class ProxyController < Cmdb::ApplicationController
      include Cmdb::Device42Constants

      skip_before_action :load_object
      before_action :validate_content_length, only: [:get_in_touch]

      ENDPOINTS_BY_NAME.keys.each do |name|
        define_method name do
          make_request
        end
      end

      private

      def validate_content_length
        params[cname].permit(Cmdb::Device42Constants::DISCOVERY_HUB_CONTENT_FIELD, ApiConstants::DEFAULT_PARAMS)
        render_request_error(:max_size_reached, 400) if params[cname][:content].present? && params[cname][:content].size > Import::CustomField::MAX_LENGTH_MINI_PARAGRAPH
      end

      def make_request
        begin
          response_hsh = action_name.eql?('download') ? fetch_from_cache : Cmdb::Device42::Device42ApiService.new({action: action, request_body: send("#{action_name}_payload")}).call
        rescue => e
          Rails.logger.error("Error while communicating to D42 for the account #{Account.current.id} | Message: #{e.message}")
          response_hsh = { body: {}, status: 503 }
        end
        @response_data = response_hsh[:body]
        render '/response', status: response_hsh[:status]
      end

      def download_payload
        {
          email: User.current.email,
          company: Account.current.id.to_s
        }
      end

      def fetch_from_cache
        key = MemcacheKeys.multi_key(:d42_download_urls, Account.current.id, User.current.id)
        @cached_result ||= MemcacheKeys.fetch(key, 1.day.to_i) { Cmdb::Device42::Device42ApiService.new({action: action, request_body: download_payload}).call }
      end

      def get_in_touch_payload
        {
          first_name: User.current.first_name.to_s,
          last_name: User.current.last_name.to_s,
          email: User.current.email.to_s,
          mobile: User.current.mobile.to_s,
          phone: User.current.phone.to_s,
          account_id: Account.current.id.to_s,
          account_name: Account.current.full_domain,
          region: PodConfig['CURRENT_REGION'],
          email_content: sanitized_content
        }
      end

      def sanitized_content
        params[cname][:content].present? ? RailsFullSanitizer.sanitize(params[cname][:content]) : ''
      end
    end
  end
end
