# frozen_string_literal: true
module Cache
  module Memcache
    module Journeys
      module Filters
        module CustomJourneyRequestFilter
          def self.included(base)
            base.extend ClassMethods
            base.extend FetchKeyMethods
            base.include FetchKeyMethods
          end

          module ClassMethods
            def my_journey_request_filters(user, mod, account)
              account.make_current
              user.make_current
              key = send("user_#{mod}_filters_memcache_key", user, account)
              MemcacheKeys.fetch(key) do
                journey_request_user_filters(user, mod)
              end
            end

            def journey_request_user_filters(user, mod)
              joins("JOIN admin_user_accesses acc ON acc.account_id = wf_filters.account_id AND
                     acc.accessible_id = wf_filters.id AND acc.accessible_type = 'Wf::Filter'")
                .includes(:accessibles)
                .where(
                  "acc.visibility = :all_agents OR (acc.visibility = :only_me AND acc.user_id = :user_id)",
                  all_agents: ::Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents],
                  only_me: ::Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
                  user_id: user.id
                )
                .order('wf_filters.created_at DESC')
                .to_a
            end
          end

          module FetchKeyMethods
            def clear_cache
              acc = ::Account.current || account
              acc.agents_from_cache.each do |agent|
                delete_key(agent.user, acc)
              end
            end

            def clear_cache_on_create_and_delete
              acc = ::Account.current || account
              filter_accessible = visibility || cached_accessible
              if filter_accessible&.[](:visibility).to_i == ::Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
                delete_key(::User.current, acc)
              else
                clear_cache
              end
            end

            def delete_key(user, acc)
              key = send("user_#{model_class_name.downcase}_filters_memcache_key", user, acc)
              MemcacheKeys.delete_from_cache(key)
            end

            def user_journey_request_filters_memcache_key(user, acc)
              MemcacheKeys.multi_key(:user_journey_request_filters, acc.id, user.id)
            end
          end
        end
      end
    end
  end
end
