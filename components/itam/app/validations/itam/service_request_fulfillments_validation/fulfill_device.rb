# frozen_string_literal: true

module Itam
  module ServiceRequestFulfillmentsValidation
    class FulfillDevice < ApiValidation
      attr_accessor :device_ids, :requested_item_id, :stage, :device_ids, :state, :department_id, :user_id

      validates :device_ids, required: true, data_type: { rules: Array , allow_nil: false}, array: { custom_numericality: { only_integer: true, greater_than: 0 } }
      validates :requested_item_id, required: true, custom_numericality: { allow_nil: false, only_integer: true, force_allow_string: true, greater_than: 0, less_than: ::Cmdb::CmdbConstants::MAX_BIGINT_VAL, custom_message: :min_max_exceeded, message_options: { min_value: 1, max_value: ::Cmdb::CmdbConstants::MAX_BIGINT_VAL - 1 }}
      validates :stage, required: true, custom_inclusion: { in: ::Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN.values - [::Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:cancelled]] }
      validates :state, required: true, custom_inclusion: { in: ::Itam::Constants::CI_STATES.keys }
      validates :department_id, :user_id, custom_numericality: { allow_nil: true, only_integer: true, force_allow_string: true, greater_than: 0, less_than: ::Cmdb::CmdbConstants::MAX_BIGINT_VAL, custom_message: :min_max_exceeded, message_options: { min_value: 1, max_value: ::Cmdb::CmdbConstants::MAX_BIGINT_VAL - 1 }}

      def initialize(request_params, item = nil, allow_string_param = false)
        super(request_params, nil, allow_string_param)
      end
    end
  end
end
