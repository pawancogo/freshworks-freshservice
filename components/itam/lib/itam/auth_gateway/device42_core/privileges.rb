# frozen_string_literal: true
# This module is responsible for managing privileges for Device42.
module Itam
  module AuthGateway
    module Device42Core
      module Privileges
        extend self

        def for(user)
          user.agent? ? privileges_for_agent(user) : privileges_for_requester(user)
        end

        private

        def privileges_for_requester(user)
          {
            only_assets_assigned_to_them: Helpdesk::TicketField.is_attach_ci_visible?(Account.current) || Itil::ChangeField.attach_assets?(Account.current.id),
            search_and_associate_any_asset: Helpdesk::TicketField.portal_ci_search_enabled?(Account.current) || Itil::ChangeField.attach_all?(Account.current.id)
          }
        end

        def module_privileges_mapping
          YAML.load_file(Engine.root.join('config', 'itam_privileges.yml'))
        end

        def redis_key
          Redis::RedisKeys.key(:itam_agent_privileges, Account.current.id)
        end

        def privileges_for_agent(user)
          return agent_privileges_from_redis(user.id) if BaseRedis.hexists(redis_key, user.id)
          construct_agent_privileges_hash(user)
        end

        def agent_privileges_from_redis(user_id)
          JSON.parse(BaseRedis.get_value_from_hash_key(redis_key, user_id), symbolize_names: true)
        end

        def construct_agent_privileges_hash(user)
          agent_privileges = {}
          module_privileges_mapping.each do |module_name, privileges|
            privileges.each do |privilege|
              agent_privileges[privilege] = privilege_based_on_module(module_name, privilege, user)
            end
          end
          BaseRedis.add_to_hash(redis_key, user.id, agent_privileges.to_json)
          agent_privileges
        end

        def privilege_based_on_module(module_name, privilege, user)
          if module_name == :admin
            admin_role_privilege(privilege, user)
          else
            user.privileged_workspaces_groups_by_scope(module_name, privilege)
          end
        end

        def admin_role_privilege(privilege, user)
          if user.privileged_workspace_from_cache[privilege]
            { all: { ws: user.privileged_workspace_from_cache[privilege] } }
          else
            {}
          end
        end
      end
    end
  end
end
