# frozen_string_literal: true

module Ticket
  module ItamCommonMethods
    private

    def ci_max_impact(items_hash)
      items_hash.transform_keys! { |k| Itam::Cmdb::Request::ITEM_TYPE_BY_ID[k] }
      cis = Itam::Cache::ConfigItem.fetch_data(items_hash)
      return 0 if errors_present?(cis)
      impacts_array = Itam::Cmdb::Request::ITEM_TYPE.keys.flat_map do |item_type|
        cis.fetch(item_type, []).map { |ci| Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[ci['impact']&.to_sym] || 0 }
      end
      impacts_array.max || 0
    end

    def errors_present?(res)
      errors = res.empty? || res['errors'].present?
      Rails.logger.info("Error while fetching D42 CIs for account #{Account.current.id}| response: #{res}") if errors
      errors
    end
  end
end
