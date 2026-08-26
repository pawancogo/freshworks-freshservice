# frozen_string_literal: true

module Seeds
  module Workspace
    module Itsm
      class Groups < Seeds::BaseFixture
        def seed
          return if current_workspace.cloned_workspace?
          template_type = Current.workspace_creation_seeding[:template_type].to_sym
          seed_workspace_data_groups(template_type)
        end

        private

        def workspace_id
          Current.workspace_creation_seeding[:workspace_id]
        end

        def workspace_name
          Current.workspace_creation_seeding[:workspace_name]
        end

        def get_unique_group_name(workspace_name, group_name)
          existing_group_names = current_account.groups_from_cache.map(&:name).to_set
          return group_name unless existing_group_names.include?(group_name)
          return "#{workspace_name} #{workspace_id} - #{group_name}"
        end

        def seed_workspace_data_groups(template_type)
          Group.seed_many(:account_id, :name, GroupConstants::TEMPLATE_DEFAULT_AGENT_GROUPS_WITH_DESCRIPTION[:itsm][template_type].map do |f|
            {
              account_id: current_account.id,
              name: get_unique_group_name(workspace_name, f[0]),
              description: f[1],
              workspace_id: workspace_id,
              business_function: Group::BUSINESS_FUNCTION_SIGNUP_MAPPING[template_type]
            }
          end
          )
        end
      end
    end
  end
end
