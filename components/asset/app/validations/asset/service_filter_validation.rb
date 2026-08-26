# frozen_string_literal: true
module Asset
  class ServiceFilterValidation < AssetFilterValidation
    def self.create(params)
      const_get(params[:action].classify).new(params)
    end

    class Index < AssetFilterValidation::Index
      validates :order_by, custom_inclusion: { in: ServiceConstants.sortable_base_fields + ServiceConstants.associated_order_by, allow_nil: false, required: false }

      def initialize(request_params, item = nil, allow_string_param = true)
        super(request_params, item, allow_string_param)
      end

      attr_accessor :query_hash

      validate :validate_query_hash, if: -> { query_hash.present? }

      private

      def validate_query_hash
        allowed_fields = Asset::ServiceConstants.filterable_fields
        allowed_fields |= Ticket::ApiTicketConstants::WORKSPACE_FIELD if Account.current.multi_workspace_mode?
        query_hash.each_with_object([]) do |cond|
          errors.add(:query_hash, :invalid_value) and return unless allowed_fields.include? cond['condition']
          if cond['condition'].eql? 'asset_type_id'
            cond['value'].each { |value| errors.add(:query_hash, :not_service_asset_type) and return unless Cmdb::CiType.find_from_cache({id: value}, true)&.is_services? }
          end
        end
      end
    end
  end
end
