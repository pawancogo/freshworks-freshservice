# frozen_string_literal: true
module Itil
  class AssetsDelegator < BaseDelegator
    attr_accessor :item_ids, :cmdb_request_id, :cmdb_request, :cmdb_request_type

    validate :set_cmdb_request_type, if: -> { @cmdb_request_type.present? }
    validate :validate_item_ids, on: :associate
    validate :validate_cmdb_request_id, on: :detach

    private

    def initialize(params, item)
      @item_ids = params[:item_ids]
      @cmdb_request_id = params[:cmdb_request_id]
      @cmdb_request_type = params[:cmdb_request_type]
      @item = item
    end

    def validate_item_ids
      permissible_assets = allowed_assets(item_ids)
      valid_asset_display_ids = permissible_assets.map(&:display_id)
      invalid_assets = item_ids.reject { |asset_id| valid_asset_display_ids.include?(asset_id) }
      errors.add(:item_ids, :invalid_item_ids) and return if invalid_assets.present?
      valid_asset_ids = permissible_assets.map(&:id) - scoper_items.map(&:item_id)
      errors.add(:item_ids, :invalid_item_ids) and return if valid_asset_ids.blank?
      self.item_ids = valid_asset_ids.join(',')
    end

    def validate_cmdb_request_id
      cmdb_req = scoper_items.find_by(id: cmdb_request_id)
      errors.add(:cmdb_request_id, :invalid_cmdb_request_id) and return if cmdb_req.blank?
      permissible_config_item = scoper.find_by(id: cmdb_req.item_id)
      errors.add(:cmdb_request_id, :access_denied) and return if permissible_config_item.blank?
      self.cmdb_request = cmdb_req
    end

    def allowed_assets(asset_display_ids)
      scoper.active.where(display_id: asset_display_ids).select(:id, :display_id)
    end

    def set_cmdb_request_type
      self.cmdb_request_type = Cmdb::Request::ITEM_TYPE[:cmdb_service]
    end

    def scoper_items
      return @item.cmdb_requests if @cmdb_request_type.nil?
      @item.cmdb_impacted_service_requests
    end

    def scoper
      Account.current.config_items.permissible(User.current)
    end
  end
end
