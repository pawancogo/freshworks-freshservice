# frozen_string_literal: true
FactoryBot.define do
  factory :user do
    sequence(:name) { |n| "#{Faker::Name.name}#{n}" }
    sequence(:email) { |n| "#{Faker::Internet.email}#{n}" }
    time_zone { 'Chennai' }
    active { 1 }
    helpdesk_agent { 0 }
    phone { Faker::PhoneNumber.phone_number }
    mobile { Faker::PhoneNumber.phone_number }
    crypted_password { "5ceb256c792bcf9dab05c8a00775fc13b42a6abd516f130acd76ab81af046d49a1fc5062bec4f27b77580348de6d8c510c7ff6b29f720694ff39a5bfd69c604d" }
    sequence(:single_access_token) { |n| "#{Faker::Lorem.characters(number: 19)}#{n}" }
    password_salt { "Hd8iUst0Jr5TWnulZhgf" }
    sequence(:persistence_token) { |n| "#{Faker::Lorem.characters(number: 127)}#{n}" }
    delta { 1 }
    language { "en" }
    deleted { false }
    work_schedule { nil }

    factory :user_agent do
      helpdesk_agent { 1 }
      role_ids { [Account.current.roles.find_by(name: 'IT Agent').id] }
      after(:create) do |user|
        # Always create agent if not present
        create_list(:agent, 1, user: user) if user.agent.blank?

        # Always ensure workspace privileges are set up correctly
        # Create workspace privileges and user roles properly
        it_agent_role = ::Account.current.roles.find_by(name: 'IT Agent')
        if it_agent_role
          # Create user role for all available workspaces to ensure proper privilege coverage
          ::Account.current.workspaces.each do |workspace|
            user.user_roles.create({
              role_id: it_agent_role.id,
              workspace_id: workspace.display_id,
              scope: ::User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']
            })

            # Create workspace privilege and manually trigger privilege calculation
            ws_privilege = user.workspace_privileges.find_or_create_by(workspace_id: workspace.display_id)
            ws_privilege.populate_privileges_and_scopes
            ws_privilege.save!
          end
        end
      end
    end

    factory :user_admin do
      helpdesk_agent { 1 }
      role_ids { [Account.current.roles.find_by(name: 'Admin').id] }
      after(:create) do |user|
        next if user.agent.present?
        create_list(:agent, 1, user: user)
      end
    end

    factory :user_account_admin do
      helpdesk_agent { 1 }
      role_ids { [Account.current.roles.find_by(name: 'Account Admin').id] }
      after(:create) do |user|
        next if user.agent.present?
        create_list(:agent, 1, user: user)
      end
    end

    factory :user_agent_with_config_privilege do
      helpdesk_agent { 1 }
      transient do
        privilege_list { [:manage_configuration_settings] }
        role_name { "Config Agent #{::SecureRandom.hex(4)}" }
      end

      # Don't set role_ids here - we'll create the custom role in after(:create)
      role_ids { [] }

      after(:create) do |user, evaluator|
        # Create agent if not present
        create_list(:agent, 1, user: user) if user.agent.blank?

        # Create custom role with specified privileges
        config_role = ::FactoryBot.create(:roles, {
          name: evaluator.role_name,
          description: "Test role with configuration privileges",
          privilege_list: evaluator.privilege_list,
          role_type: 0
        })

        # Remove any existing user roles first
        user.user_roles.destroy_all

        # Create user role for all available workspaces
        ::Account.current.workspaces.each do |workspace|
          user.user_roles.create({
            role_id: config_role.id,
            workspace_id: workspace.display_id,
            scope: ::User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']
          })

          # Create workspace privilege and manually trigger privilege calculation
          ws_privilege = user.workspace_privileges.find_or_create_by(workspace_id: workspace.display_id)
          ws_privilege.populate_privileges_and_scopes
          ws_privilege.save!
        end
      end
    end
  end

  factory :agent do
    signature { 'Regards' }
    available { true }
    license_type { :it_agent }
    user
  end
end
