# frozen_string_literal: true
module FsApi
  module Auth
    # This handles the freshid based heimdall authentication
    class FreshidHeimdallAuthentication < BaseAuthenticator
      attr_reader :req_headers, :cookies

      HEIMDALL_STATUS_HEADER_SUCCESS = 'RESOLVED'.freeze

      HEADER = {
        user_email: 'X-FW-AUTH-USER-EMAIL',
        org_id: 'X-FW-AUTH-ORG-ID',
        domain: 'X-FW-AUTH-DOMAIN',
        user_id: 'X-FW-AUTH-USER-ID',
        status: 'X-FW-HEIMDALL-STATUS',
        authorization: 'X-FW-Authorization'
      }.freeze

      def initialize(request_headers = {}, cookies = {})
        @req_headers = request_headers
        @cookies = cookies
      end

      def authenticate
        return nil unless freshid_heimdall_authenticable?
        @original_user = fetch_original_user
        if assumed_user?
          Rails.logger.debug "Assuming user: #{cookies.signed[:assumed_user].present?} :: #{cookies.signed[:assumed_user]}"
          user = Account.current.users.find_by(id: cookies.signed[:assumed_user])
        else
          user = @original_user
        end
        Rails.logger.info "Freshid heimdall authentication successful for user"
        user
      end

      def fetch_original_user(user_id = nil)
        user_id ||= req_headers[HEADER[:user_id]]
        return nil if user_id.blank?
        AuthHelper.get_user_by_fid_uid(user_id)
      end

      private

      def freshid_heimdall_authenticable?
        valid_headers? && valid_status? && account_in_org?
      end

      def assumed_user?
        cookies.signed[:assumed_user].present?
      end

      def account_in_org?
        AuthHelper.valid_organisation_by_id?(req_headers[HEADER[:org_id]])
      end

      def valid_headers?
        HEADER.each do |_key, header_name|
          Rails.logger.info "#{header_name}: #{req_headers[header_name]}"
        end
        HEADER.values.all? { |header| req_headers[header].present? }
      end

      def valid_status?
        freshid_heimdall_status_header == HEIMDALL_STATUS_HEADER_SUCCESS
      end
      def freshid_heimdall_status_header
        @freshid_heimdall_status_header ||= req_headers[HEADER[:status]]
      end
    end
  end
end
