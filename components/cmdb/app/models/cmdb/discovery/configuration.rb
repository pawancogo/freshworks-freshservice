# frozen_string_literal: true
module Cmdb
  module Discovery
    class Configuration < ApplicationRecord
      not_sharded

      self.table_name = 'discovery_configurations'
      self.primary_key = :id

      TYPE = { mac_model_identifier: 1, os_name: 2 }

      class << self
        def get_mac_model_from_cache(model_name)
          mac_model_mapping[model_name.to_sym]
        end

        def mac_model_mapping
          MemoizeUntil.day(:mac_model_mapping) do
            Cmdb::Discovery::Configuration.where(entry_type: TYPE[:mac_model_identifier] ).each_with_object({}) { |model, hash| hash[model.key.to_sym] = model.value }
          end
        end
      end
    end
  end
end
