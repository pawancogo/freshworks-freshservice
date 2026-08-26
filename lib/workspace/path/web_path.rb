# frozen_string_literal: true
class Workspace
  module Path
  class WebPath
    def matches?(request)
      host_url = request.host
      shardmapping = ShardMapping.fetch_by_domain(host_url)
      return false if shardmapping.blank?
      Sharding.run_on_shard(shardmapping.shard_name) do
        Portal.fetch_by_url(host_url)&.account || Account.fetch_by_full_domain(host_url)
        true
      end
    end
  end
  end
end
