# frozen_string_literal: true
module Cmdb
  module Device42Constants
    YAML.load_file(Rails.root.join('components/cmdb/config/device42.yml'))[Rails.env].each do |k, v|
      Cmdb::Device42Constants.const_set(k.upcase, v)
    end

    DISCOVERY_HUB_CONTENT_FIELD = 'content'.freeze
  end
end
