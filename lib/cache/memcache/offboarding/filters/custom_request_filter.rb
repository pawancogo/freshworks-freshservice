# frozen_string_literal: true
module Cache
  module Memcache
    module Offboarding
      module Filters
        module CustomRequestFilter
          def self.included(base)
            base.extend ClassMethods
            base.extend FetchKeyMethods
            base.send :include, FetchKeyMethods
          end

          module ClassMethods
            def my_request_filters(user, mod, account)
              account.make_current
              user.make_current
              key = send("user_#{mod}_filters_memcache_key", user, account )
              MemcacheKeys.fetch(key) do
                esm_user_filters(user, mod)
              end
            end

            def esm_user_filters(user, mod)
              joins("JOIN admin_user_accesses acc ON acc.account_id =  wf_filters.account_id AND
              acc.accessible_id = wf_filters.id AND acc.accessible_type = 'Wf::Filter'").includes(:accessibles).where(
              ["acc.visibility = ? OR (acc.visibility = ? AND acc.user_id = ?)",
              ::Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents],
              ::Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me], user.id ]).order('created_at desc').to_a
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
              filter_accessible = visibility.nil? ? cached_accessible : visibility
              if filter_accessible[:visibility].to_i == ::Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
                delete_key(::User.current, acc)
              else
                clear_cache
              end
            end

            def delete_key(user, acc)
              key = send("user_#{model_class_name.split('::')[1].downcase}_filters_memcache_key", user, acc )
              MemcacheKeys.delete_from_cache(key)
            end

            def user_offboardingrequest_filters_memcache_key(user, acc)
              MemcacheKeys.multi_key(:user_employee_offboarding_filters, acc.id, user.id)
            end
          end
        end
      end
    end
  end
end
