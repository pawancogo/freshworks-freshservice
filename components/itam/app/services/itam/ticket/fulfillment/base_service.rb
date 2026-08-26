# frozen_string_literal: true

module Itam
  module Ticket
    module Fulfillment
      class BaseService < ApplicationService
        attr_reader :catalog_requested_item, :stage, :failed, :successful

        def initialize(params)
          @catalog_requested_item = params[:catalog_requested_item]
          @stage = params[:stage]
          @failed = []
          @successful = []
        end

        def execute
          yield if block_given?
          update_catalog_requested_item_stage
          self
        rescue StandardError => e
          Rails.logger.error("Fulfillment failed | Service: #{self.class.name} | Account: #{Account.current&.id} | Error: #{e.message} | Backtrace: #{e.backtrace&.first}")
          self
        end

        def response_data
          {
            success: success?,
            successful_items: successful.map(&:id),
            failed_items: errors
          }
        end

        def response_status
          if success?
            201
          elsif partial_success?
            207
          else
            400
          end
        end

        private

        def create_itam_cmdb_request(item_id, item_type)
          conditions = { item_id: item_id, item_type: item_type }

          return if catalog_requested_item.service_request.cmdb_requests.where(conditions).exists?

          conditions[:requested_item_id] = catalog_requested_item.id
          association = catalog_requested_item.service_request.cmdb_requests.build(conditions)

          association.save!
          successful << association
        rescue StandardError => e
          Rails.logger.error("Failed to create CMDB association | Item ID: #{item_id} | Item Type: #{item_type} | Account: #{Account.current&.id} | Error: #{e.message} | Backtrace: #{e.backtrace&.first}")
          track_failure(item_id, item_type, e.message)
        end

        def update_catalog_requested_item_stage
          catalog_requested_item.update!(stage: stage)
        rescue StandardError => e
          Rails.logger.error("Exception while updating catalog requested item stage | Item ID: #{catalog_requested_item.id} | Stage: #{stage} | Account: #{Account.current&.id} | Error: #{e.message} | Backtrace: #{e.backtrace&.first}")
          track_failure(catalog_requested_item.id, 'catalog_requested_item', "Failed to update stage: #{e.message}")
        end

        def track_failure(item_id, item_type, error_message)
          failed_item = OpenStruct.new(
            id: item_id,
            type: item_type,
            errors: ActiveModel::Errors.new(self).tap { |e| e.add(:base, error_message) }
          )
          failed << failed_item
        end

        def log_external_service_error(operation, item_id, error)
          Rails.logger.error("Failed to #{operation} | Item ID: #{item_id} | Account: #{Account.current&.id} | Error: #{error.message} | Backtrace: #{error.backtrace&.first}")
        end

        def success?
          failed.empty?
        end

        def partial_success?
          failed.present? && successful.present?
        end

        def errors
          failed.map do |item|
            if item.respond_to?(:errors)
              error_messages = item.errors.respond_to?(:full_messages) ? item.errors.full_messages : [item.errors.to_s]
            else
              error_messages = ['Unknown error']
            end

            {
              id: item.respond_to?(:id) ? item.id : nil,
              type: item.respond_to?(:type) ? item.type : item.class.name.demodulize.underscore,
              errors: error_messages.join(', ')
            }
          end
        end
      end
    end
  end
end
