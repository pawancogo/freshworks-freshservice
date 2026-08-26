# frozen_string_literal: true
module Itam
  module Services
    module Cmdb
      class BusinessServiceWriter < BaseWriter
        def post(payload)
          super(URI.encode_www_form(payload), business_services_endpoint, { 'Content-Type' => Itam::AuthGateway::Device42Core::Constants::CONTENT_TYPES[:form] })
        end

        private

        def business_services_endpoint
          Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:business_services]
        end
      end
    end
  end
end
