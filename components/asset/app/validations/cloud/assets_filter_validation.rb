# frozen_string_literal: true
module Cloud
  class AssetsFilterValidation < ::Asset::AssetFilterValidation
    def self.create(params)
      const_get(params[:action].classify).new(params)
    end

    class Index < ::Asset::AssetFilterValidation::Index
      def initialize(request_params, item = nil, allow_string_param = true)
        super(request_params, item, allow_string_param)
      end

      attr_accessor :order_by, :search, :filter_name, :query_hash

      validates :search, data_type: { rules: String }, custom_length: { minimum: 2, maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }
      validates :filter_name, custom_inclusion: { in: Cloud::CloudConstants::STATIC_VIEWS_TO_DEFAULT_FILTER_NAME.keys }
      validate :validate_filter_on_trash_view
      validate :validate_query_hash, if: -> { query_hash.present? }

      private

      def validate_filter_on_trash_view
        errors.add(:query_hash, :asset_filters_not_allowed_in_trash) if filter_name.eql?('deleted') && query_hash.present?
      end

      def validate_query_hash
        query_hash_validator = Asset::FilterQueriesValidation.new({ query_hash: query_hash })
        return if query_hash_validator.valid?
        errors.merge!(query_hash_validator.errors)
      end
    end
  end
end
