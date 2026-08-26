# frozen_string_literal: true
module Itam
  module Services
    module Cmdb
      class ConfigItemsReader < ApplicationService
        include Itam::AuthGateway::Device42Core::Constants
        include Itam::Constants
        include Itam::Utils::QueryHelper

        def list(ci_hash, columns = [], options = {}) # ci_hash => { business_services: [], assets: [], devices: [], resources: [] }
          ci_hash.transform_keys! { |k| API_KEYS_BY_CONFIG_ITEM_NAMES[k].to_sym } # change key 'business_services' to 'businessapps'
          response = Itam::Utils::ApiClientService.new.get(build_query_params(ci_hash, columns, options), ENDPOINTS[:config_items])
          response.transform_keys { |k| (CONFIG_ITEM_NAMES_BY_API_KEYS[k]) || k }.with_indifferent_access # change key 'businessapps' to 'business_services'
        end
      end
    end
  end
end
