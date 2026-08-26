# frozen_string_literal: true
class FulfillRequestValidation < ApiValidation
  attr_reader :params, :catalog_requested_item, :assets_mapping_by_id

  validate :validate_quantity, if: -> { params[:quantity].present? }

  def initialize(request_params, catalog_requested_item, assets)
    @params = request_params
    @catalog_requested_item = catalog_requested_item
    @assets_mapping_by_id = assets.index_by(&:display_id)
  end

  private

  def validate_quantity
    params[:quantity].each do |asset_id, availed_quantity|
      requested_asset = assets_mapping_by_id[asset_id.to_i]
      errors.add(:quantity, :invalid_quantity) if availed_quantity <= 0 || availed_quantity > ([catalog_requested_item.quantity, requested_asset.quantity].min)
    end
  end
end
