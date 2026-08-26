# frozen_string_literal: true

module Itam
  module Services
    module Cmdb
      class DevicesWriter < BaseWriter
        def update(device_id, options = {})
          put(device_id, URI.encode_www_form(options[:body]), devices_endpoint, { 'Content-Type' => Itam::AuthGateway::Device42Core::Constants::CONTENT_TYPES[:form] })
        end

        private

        def devices_endpoint
          Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:devices]
        end
      end
    end
  end
end
