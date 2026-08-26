# frozen_string_literal: true

module Cache
  module Memcache
    module RequesterGroup
      include MemcacheKeys

      def members_count_from_cache
        @_members_count ||= begin
          key = MemcacheKeys.multi_key(:requester_group_members_count, account_id, id)
          MemcacheKeys.fetch(key) { requester_group_mappings.count }
        end
      end

      def clear_members_count_cache
        @_members_count = nil
        MemcacheKeys.delete_from_cache(MemcacheKeys.multi_key(:requester_group_members_count, account_id, id))
      end
    end
  end
end
