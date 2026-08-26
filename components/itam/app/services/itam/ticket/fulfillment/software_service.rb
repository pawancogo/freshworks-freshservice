# frozen_string_literal: true

module Itam
  module Ticket
    module Fulfillment
      class SoftwareService < BaseService
        attr_reader :software_id, :software_name, :user_id

        def initialize(params)
          super(params)
          @software_id = params.dig(:software, 'id')
          @software_name = params.dig(:software, 'name')
          @user_id = params[:user_id]
        end

        def execute
          super do
            create_itam_cmdb_request(software_id, Itam::Cmdb::Request::SOFTWARE_TYPE)
            create_software_in_use
          end
        end

        private

        def create_software_in_use
          # rubocop:disable Rails/SkipsModelValidations
          # Freshservice: No downstream impact
          # SoftwareDetailsWriter is a service. This is not an active record model.
          Itam::Services::Cmdb::SoftwareDetailsWriter.new.upsert({ body: software_detail_params })
        rescue StandardError => e
          log_external_service_error("create software in use for software #{software_name}", software_id, e)
          track_failure(software_id, 'software', e.message)
        end

        def software_detail_params
          {
            software: software_name,
            user_id: user_id
          }
        end
      end
    end
  end
end
