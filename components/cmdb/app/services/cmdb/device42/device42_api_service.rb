# frozen_string_literal: true
module Cmdb
  module Device42
    class Device42ApiService < ApplicationService
      include Cmdb::Device42Constants

      attr_reader :action_name, :payload
      def initialize(params)
        @action_name = params[:action].to_s
        @payload = params[:request_body].to_json
      end

      def call
        make_api_request
      end

      private

      def make_api_request
        resource = ENDPOINTS_BY_NAME[action_name]
        response = ServiceHelpers::Device42ServiceClient.new(headers, payload, :post, construct_url(resource), :device42, options).make_request
        handle_response(response)
      end

      def headers
        {
          accept: :json,
          content_type: :json
        }
      end

      def construct_url(endpoint)
        endpoint.eql?('certgen') ? "#{WEB_URL}/freshservice/#{endpoint}" : "#{WEB_URL}/#{endpoint}"
      end

      def options
        add_certificate_to_options || {}
      end

      def add_certificate_to_options
        certificate_from_s3 = fetch_certificate
        encrypt_certificate(certificate_from_s3)
      end

      def encrypt_certificate(hsh)
        return if hsh.blank?
        hsh = hsh.with_indifferent_access
        client_cert = OpenSSL::X509::Certificate.new(hsh[:cert])
        client_key  = OpenSSL::PKey::RSA.new(hsh[:pvt_key])
        { ssl_client_cert: client_cert, ssl_client_key: client_key, ssl_ca_file: nil }
      end

      def fetch_certificate
        MemoizeUntil.day(:device42_cert) { fetch_cert_from_s3 }
      end

      def fetch_cert_from_s3
        certificate_hash = {}
        certificate_path = "#{CERTIFICATE_PATH}/#{CommonConstants::POD_NAME_REGION_MAP[PodConfig['CURRENT_POD']]}/#{CERTIFICATE_FILE_NAME}"
        certificate_private_key_path = "#{CERTIFICATE_PATH}/#{CommonConstants::POD_NAME_REGION_MAP[PodConfig['CURRENT_POD']]}/#{CERTIFICATE_PRIVATE_KEY_FILE_NAME}"
        begin
          certificate_hash[:cert] = CloudAdapter::Storage.read(certificate_path, CERTIFICATE_BUCKET_NAME, { region: PodConfig['GLOBAL_REGION'] })
          certificate_hash[:pvt_key] = CloudAdapter::Storage.read(certificate_private_key_path, CERTIFICATE_BUCKET_NAME, { region: PodConfig['GLOBAL_REGION'] })
        rescue => e
          Rails.logger.error("Error occurred while reading d42 certificate from S3 | Error: #{e} | Trace: #{e.backtrace.take(10)}")
          certificate_hash = {}
        end
        certificate_hash
      end

      def handle_response(response)
        { body: JSON.parse(response.body), code: response.code }
      end
    end
  end
end
