# frozen_string_literal: true
module Asset::AssetFilterValidationHelper
  def validate_include
    @include_array = include.split(',').map!(&:strip)
    return if @include_array.present? && (@include_array - Asset::AssetConstants::SIDE_LOADING).blank?
    errors.add(:include, :not_included, list: Asset::AssetConstants::SIDE_LOADING.join(', '))
  end

  def skip_fql_validation?
    # private API from PO - add_to_inventory depends on DB query, hence skipping FQL validation
    private_api? && @query.present? && @query.include?('product_id:') && @source.present?
  end

  def null_value?(attribute)
    attribute.is_a?(String) && attribute.eql?('null')
  end

  def list_query_params_present?
    @asset_state.present? || @location_id.present? || @asset_type_id.present?
  end

  def validate_filter_by_db
    errors.add(:base, :filter_search_not_allowed) if @query.present? || @filter.present? || @search.present?
  end
end
