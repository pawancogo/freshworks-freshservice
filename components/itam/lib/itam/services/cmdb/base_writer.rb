# frozen_string_literal: true
module Itam
  module Services
    module Cmdb
      class BaseWriter < ApplicationService

        def post(body, endpoint, headers = {})
          api_client.post(body, endpoint, headers)
        end

        def put(id, body, endpoint, headers = {})
          validate_id!(id)
          api_client.put(id, body, endpoint, headers)
        end

        private

        def validate_id!(id, name = 'id')
          raise ArgumentError, "#{name} cannot be blank" if id.blank?
        end

        def api_client
          @api_client ||= Itam::Utils::ApiClientService.new
        end
      end
    end
  end
end
