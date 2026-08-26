# frozen_string_literal: true
module Seeds
  module Account
    module Msp
      class Groups < Seeds::BaseFixture
        def seed
          return if current_account.cloned_account?
          set_current_user
          seed_account_data_groups
        end

        private

        def set_current_user
          current_account.system_user_from_cache.make_current
        end

        def seed_account_data_groups
          global_workspace = current_account.global_workspace_from_cache
          Group.seed_many(:account_id, :name, GroupConstants::TEMPLATE_DEFAULT_AGENT_GROUPS_WITH_DESCRIPTION[:msp][:it].map do |f|
            {
              account_id: current_account.id,
              name: f[0],
              description: f[1],
              workspace_id: global_workspace.display_id,
              business_function: Group::BUSINESS_FUNCTION_SIGNUP_MAPPING[:it]
            }
          end
          )
        end
      end
    end
  end
end
