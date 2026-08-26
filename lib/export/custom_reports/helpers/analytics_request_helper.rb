# frozen_string_literal: true

module Export::CustomReports::Helpers
  class AnalyticsRequestHelper
    class << self
      def create_analytic_report(token = nil, account_id = Account.current.id, migration_payload)
        make_analytics_request({headers: header(token, account_id), payload: migration_payload, url: reports_url, action: :post})
      end

      def fetch_analytics_application_attributes(token = nil)
        make_analytics_request({headers: header(token).merge!(applicationId: Export::CustomReports::Constants::Common::ANALYTIC_APPLICATION_ID), payload: nil, url: get_application_attr_url, action: :get})
      end

      def fetch_analytics_resource_metas(token = nil, type = nil)
        make_analytics_request({headers: header(token), payload: nil, url: resource_meta_url(type), action: :get})
      end

      def edit_analytics_report(token, payload, account_id = Account.current.id)
        make_analytics_request({headers: header(token, account_id), payload: payload, url: reports_url, action: :put})
      end

      def delete_analytic_report(token = nil, destroy_params = nil)
        make_analytics_request({headers: header(token), payload: destroy_params, url: reports_url, action: :delete})
      end

      def fetch_analytics_report_meta(token = nil, existing_id)
        headers = header(token, Account.current.id)
        new_offset = 0
        total_reports = ''
        loop do
          report_url = reports_url(25, new_offset)
          response = make_analytics_request({headers: headers, payload: nil, url: report_url, action: :get})
          response['reportsMeta'].reverse_each do |report|
            return report if report['existingId'] == existing_id
          end
          new_offset = total_reports = response['totalReports'] if total_reports.blank?
          new_offset = new_offset - 25
          break if new_offset <= 0
        end
        nil
      end

      private

      def make_analytics_request(args)
        sc = ServiceHelpers::ServiceClient.new(args[:headers], args[:payload].to_json, args[:action], args[:url], :freshvisuals)
        sc.instance_variable_set("@circuit_config", {read_timeout: 150, open_timeout: 150})
        response = sc.make_request
        raise RequestFailedError.new(response) unless response.code == 200
        JSON.parse(response)['response']
      end

      def reports_url(limit = nil, offset = nil)
        url = "#{FRESHVISUALS_CONFIG['base_url']}/api/meta/reports"
        url = "#{url}?offset=#{offset}&limit=#{limit}" if !!limit && !!offset
        url
      end

      def resource_meta_url(type)
        if type.nil?
          "#{FRESHVISUALS_CONFIG['base_url']}/api/meta/resource-ids"
        else
          "#{FRESHVISUALS_CONFIG['base_url']}/api/meta/resources/#{type}"
        end
      end

      def get_application_attr_url
        "#{FRESHVISUALS_CONFIG['base_url']}/api/meta/application-attributes"
      end

      def header(token, tenant_id = nil)
        auth_token = token || Export::CustomReports::Helpers::AuthHelper.instance.fetch_auth_token(false)
        header = {
          'Content-Type': 'application/json',
          'x-auth-token': auth_token
        }
        header.merge!('tenantId': tenant_id) if tenant_id.present?
        header
      end

      class RequestFailedError < StandardError
        def initialize(response)
          @response_body = response
        end

        def message
          'Analytics api request failed'
        end

        def get_error_response
          @response_body
        end
      end
    end
  end
end
