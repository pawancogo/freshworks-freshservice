# frozen_string_literal: true

module Itam
  module Ticket
    module Fulfillment
      class DevicesService < BaseService
        attr_reader :devices, :state, :department_id, :user_id

        def initialize(params)
          super(params)
          @devices = params[:devices]
          @state = params[:state]
          @department_id = params[:department_id]
          @user_id = params[:user_id]
        end

        def execute
          super do
            devices.each do |device|
              device_id = device['device_id']
              create_itam_cmdb_request(device_id, Itam::Cmdb::Request::ITEM_TYPE[:devices])
              update_device(device_id)
            end
          end
        end

        private

        def update_device(device_id)
          Itam::Services::Cmdb::DevicesWriter.new.update(device_id, { body: update_device_params })
        rescue StandardError => e
          log_external_service_error("update device #{device_id} in CMDB", device_id, e)
          track_failure(device_id, 'device', e.message)
        end

        def update_device_params
          {
            state: Itam::Constants::CI_STATES[state],
            department_id: department_id,
            user_id: user_id
          }
        end
      end
    end
  end
end
