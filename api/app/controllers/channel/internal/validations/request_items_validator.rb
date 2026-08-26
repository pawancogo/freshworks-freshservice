# frozen_string_literal: true
module Channel
  module Internal
    module Validations
      class RequestItemsValidator < ApiValidation
        include Catalog::MandatoryFieldValidator
        attr_accessor :subject, :agent_group_id, :workspace_id, :requester_id, :requested_for_id, :status,
                      :service_items, :flexible_mode, :custom_field_validation_errors

        validates :subject, data_type: { rules: String, required: true, allow_nil: false, message: :missing_field }, custom_length: { maximum: CommonConstants::MAX_TICKET_SUBJECT_LEN, message: :too_long }, if: -> { @action == 'create' }
        validates :requester_id, data_type: { rules: Integer, required: true, allow_nil: false, message: :missing_field }, if: -> { @action == 'create' }
        validates :requested_for_id, data_type: { rules: Integer }, if: -> { @requested_for_id.present? }
        validates :workspace_id, data_type: { rules: Integer }, if: -> { @workspace_id.present? }
        validates :agent_group_id, data_type: { rules: Integer }, if: -> { @agent_group_id.present? }
        validates :status, data_type: { rules: Integer }, if: -> { @status.present? }

        validate :validate_requester_id, if: -> { @requester_id.present? }
        validate :validate_requested_for_id, if: -> { @requested_for_id.present? }
        validate :validate_ticket_status, if: -> { @status.present? }
        validate :validate_mandatory_custom_fields, if: -> { should_validate_custom_fields? }

        def initialize(request_params, action)
          @request_params = request_params
          @action = action
          @requester_id = @request_params[:requester_id]
          @requested_for_id = @request_params[:requested_for_id]
          @workspace_id = @request_params[:workspace_id]
          @agent_group_id = @request_params[:agent_group_id]
          @status = @request_params[:status]
          @service_items = @request_params[:service_items] || []
          @flexible_mode = @request_params[:flexible_mode]
          @custom_field_validation_errors = []
          super(request_params)
        end

        def validate_requester_id
          errors.add(:requester_id, :invalid_requester_id) and return unless user_scoper.exists?(id: @requester_id)
        end

        def validate_requested_for_id
          errors.add(:requested_for_id, :invalid_requested_for_id) and return unless user_scoper.exists?(id: @requested_for_id)
        end

        def validate_ticket_status
          valid_ticket_statuses = Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.keys
          errors.add(:status, :invalid_ticket_status) and return unless valid_ticket_statuses.include?(@status)
        end

        def should_validate_custom_fields?
          Account.current.esm_default_service_items? && !@flexible_mode && @service_items.present?
        end

        def validate_mandatory_custom_fields
          collect_missing_mandatory_fields
          return if @custom_field_validation_errors.blank?

          @error_options[:custom_field_errors] = @custom_field_validation_errors
          @error_options[:code] = :missing_field
          errors.add(:service_items, :missing_mandatory_fields)
        end

        def collect_missing_mandatory_fields
          catalog_items = fetch_catalog_items
          @service_items.each do |service_item|
            process_service_item(service_item, catalog_items)
          end
        end

        def fetch_catalog_items
          Account.current.catalog_items.active.visible
                 .where(display_id: @service_items.map { |si| (si[:id] || si['id']) })
                 .index_by(&:display_id)
        end

        def process_service_item(service_item, catalog_items)
          item_id = service_item[:id] || service_item['id']
          catalog_item = catalog_items[item_id]
          return unless catalog_item

          custom_fields = service_item[:custom_fields] || service_item['custom_fields'] || {}
          missing = missing_mandatory_fields(catalog_item, custom_fields)
          return if missing.blank?

          add_validation_error(catalog_item, missing)
        end

        def add_validation_error(catalog_item, missing)
          field_labels = missing.map(&:label).join(', ')
          @custom_field_validation_errors << {
            item: catalog_item.name,
            item_id: catalog_item.display_id,
            missing_mandatory_fields: field_labels
          }
        end
        def user_scoper
          Account.current.users
        end
      end
    end
  end
end
