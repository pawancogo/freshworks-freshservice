# frozen_string_literal: true
require 'cloud_wrapper/dns'

module CloudAdapter
  module Dns
    extend self

    def get_dns_zone_id(region, domain_name)
      CloudWrapper::Dns.get_dns_zone_id(get_cloud_provider, region, domain_name)
    end

    def change_resource_record_sets(region, options)
      CloudWrapper::Dns.change_resource_record_sets(get_cloud_provider, region, options)
    end

    private

    def get_cloud_provider
      CloudAdapter.get_cloud_provider(name.demodulize.downcase)
    end
  end
end
