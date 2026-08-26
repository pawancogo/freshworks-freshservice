# frozen_string_literal: true
module Ticket
  module RequestedItemCiAssociationConcern
    extend ActiveSupport::Concern

    include Catalog::LoanedAssetHelper
    include Itam::AssetAvailabilityParamsHelper

    private

    def availability_extended?(cmdb_req)
      return false if location_id_changed? && location_id.present?
      ci = account.cmdb_requests.where(["id != ? and item_id = ? and item_type = ? and requestable_type = 'Catalog::RequestedItem' and from_date < ? && to_date > ?", cmdb_req.id, cmdb_req.item_id, cmdb_req.item_type, to_date, from_date]).first
      cmdb_req.update({from_date: from_date, to_date: to_date}) and return true unless ci
      add_no_ci_available_error if delivered? || !item.fulfillment_option_configured?
      false
    end

    def ci_type_missing?(cmdb_req)
      return false if item.fulfillment_option_configured?
      add_no_ci_available_error if cmdb_req
      true
    end

    def find_and_replace_ci(cmdb_req)
      selected_cis = find_selected_loaner_cis
      add_no_ci_available_error if selected_cis.blank?
      reserved_cis = account.cmdb_requests.where(["requestable_type = 'Catalog::RequestedItem' and item_type = ? and item_id in (?) and from_date < ? && to_date > ?", Itam::Cmdb::Request.cmdb_request_devices_item_type, selected_cis, to_date, from_date]).uniq.pluck(:item_id)
      available_cis = selected_cis - reserved_cis
      add_no_ci_available_error if available_cis.empty?
      destroy_cmdb_req(cmdb_req) if cmdb_req
      cmdb_requests.build({from_date: from_date, to_date: to_date, item_type: Itam::Cmdb::Request.cmdb_request_devices_item_type, item_id: available_cis.first, system_operation: true})
    end

    def add_no_ci_available_error
      errors.add(:base, I18n.t('catalog.service_request.no_asset', item_name: item.name))
      throw(:abort)
    end

    def associate_ci
      cmdb_requests.build(from_date: from_date, to_date: to_date, item_type: Itam::Cmdb::Request.cmdb_request_devices_item_type, item_id: avail_asset, system_operation: true)
    end

    def destroy_cmdb_req(cmdb_req)
      cmdb_req.system_operation = true
      cmdb_req.destroy
    end

    def check_availability(ci_id, cache_old_device = false)
      return unless find_loaner_ci(ci_id, cache_old_device)
      true unless account.cmdb_requests.where(["requestable_type = 'Catalog::RequestedItem' and item_type = ? and item_id = ? and from_date < ? && to_date > ?", Itam::Cmdb::Request.cmdb_request_devices_item_type, ci_id, to_date, from_date]).first
    end

    def find_selected_loaner_cis
      Account.current.itam_powered_from_device42? ? fetch_itam_devices : asset_scope(product_id: item.product_id, ci_type_id: item.ci_type_id, location_id: location_id).pluck(:config_item_id)
    end

    def find_loaner_ci(ci_id, cache_old_device = false)
      Account.current.itam_powered_from_device42? ? fetch_device_by_id(ci_id, cache_old_device) : account.config_items.active.loaner.find_by(id: ci_id)
    end

    def fetch_device_by_id(ci_id, cache_old_device = false)
      old_device_id = cmdb_requests.first&.item_id
      ci_ids = cache_old_device ? [ci_id, old_device_id] : [ci_id]
      ci = Itam::Cache::ConfigItem.fetch_data({devices: ci_ids.compact})
      return false if ci.empty? || ci['errors'].present? || (ci[:devices].find { |device| device['device_id'] == ci_id.to_i }&.dig('usage_type')&.downcase != Catalog::ItemConstants::ITEM_TYPE_BY_KEY[2].to_s)
      true
    end

    def fetch_itam_devices
      Itam::Cache::Device.fetch_data(build_list_loaner_device_args(item, {location_id: location_id}), [:device_id, :name]).pluck(:device_id)
    end
  end
end
