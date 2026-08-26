# frozen_string_literal: true

module Itam
  module Services
    module Cmdb
      class SoftwareDetailsWriter < BaseWriter
        def upsert(options = {})
          post(URI.encode_www_form(options[:body]), software_details_endpoint, { 'Content-Type' => Itam::AuthGateway::Device42Core::Constants::CONTENT_TYPES[:form] })
        end

        private

        def software_details_endpoint
          "#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:software_details]}/"
        end
      end
    end
  end
end
