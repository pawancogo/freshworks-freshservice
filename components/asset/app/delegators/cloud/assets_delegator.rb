# frozen_string_literal: true
module Cloud
  class AssetsDelegator
    def self.create(params)
      const_get(params[:action].classify).new(params)
    end

    class Index < BaseDelegator
      attr_accessor :asset_type, :query_hash, :order_by, :invalid_asset_type_id

      validate :validate_asset_type_id, if: -> { query_hash.present? }
      validate :validate_order_by_field, if: -> { order_by.present? && !invalid_asset_type_id }

      def initialize(params)
        @account = Account.current
        @query_hash = params[:query_hash]
        @asset_type_id = Cmdb::CmdbHelper::asset_type_from_query_hash(query_hash) || @account.ci_types.cloud.id
        @asset_type = Cmdb::CiType.find_from_cache({id: @asset_type_id}, true)
        @order_by = params[:order_by]
        super(params)
      end

      private

      def validate_asset_type_id
        return if @asset_type&.is_cloud?
        asset_type_query_hash_index = query_hash.find_index { |query| query[:condition] == 'ci_type_id' }
        @invalid_asset_type_id = true
        error_field = :"query_hash#{[asset_type_query_hash_index]}"
        errors.add(error_field, :invalid_cloud_asset_type, id: @asset_type_id)
      end

      def validate_order_by_field
        sortable_fields = Cloud::CloudConstants::DEFAULT_SORTABLE_FIELDS + Cmdb::CmdbHelper.custom_sortable_fields(@asset_type)
        errors.add(:order_by, :invalid_order_by) unless sortable_fields.include?(order_by)
      end
    end
  end
end
