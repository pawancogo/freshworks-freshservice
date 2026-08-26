# frozen_string_literal: true
class AdvancedAccessControlFeature < Features::Feature
  include ::AclProFeaturesInAllPlans
  after_destroy :remove_specific_group_user_roles

  private

  def remove_specific_group_user_roles
    spec_grp_role_user_ids = UserRole.where(account_id: account.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups']).uniq.pluck(:user_id)
    spec_grp_role_user_ids.each_slice(50) do |usr_id_arr|
      account.all_users.where(helpdesk_agent: true, id: usr_id_arr).find_each do |user|
        begin
          ActiveRecord::Base.transaction do
            # Idea is to convert all specified_groups scope roles to assigned_items scope roles
            # Load all user_roles related to specified_groups scope and assigned_items scope
            # Possible user_role (group by role) combinations for a single user are
            #       1. { user_id: 1, role_id: 4, scope: 0, group_id: nil,
            #            user_id: 1, role_id: 4, scope: 2, group_id: 5,
            #            user_id: 1, role_id: 4, scope: 2, group_id: 9
            #          }
            #       2. { user_id: 1, role_id: 5, scope: 0, group_id: nil,
            #            user_id: 1, role_id: 5, scope: 2, group_id: 5,
            #            user_id: 1, role_id: 5, scope: 2, group_id: 9,
            #            user_id: 1, role_id: 5, scope: 3, group_id: nil
            #          }
            #       3. { user_id: 1, role_id: 6, scope: 2, group_id: 5,
            #            user_id: 1, role_id: 6, scope: 2, group_id: 9
            #          }
            #       4. { user_id: 1, role_id: 7, scope: 2, group_id: 9
            #          }
            #       5. { user_id: 1, role_id: 8, scope: 3, group_id: nil
            #          }
            #       6. { user_id: 1, role_id: 9, scope: 2, group_id: 5,
            #            user_id: 1, role_id: 9, scope: 3, group_id: nil
            #          }
            # Ensure that only one user_role of either specified_groups scope or assigned_items scope is available for each role_id
            # Finally, we should convert all remaining specified_groups scope roles to assigned_items scope roles

            # Load all user_roles related to specified_groups scope and assigned_items scope
            spec_grp_and_res_usr_roles = user.user_roles.where(scope: User::SCOPE_MAPPING_BY_TOKEN.values_at('specified_groups', 'assigned_items')).order('group_id desc')
            spec_grp_and_res_usr_roles.group_by(&:role_id).each do |user_role_role_id, user_role_arr|
              # Ensure that only one user_role of either specified_groups scope or assigned_items scope is available for each role_id
              if user_role_arr.size > 1
                if user_role_arr.any? { |usr_role| usr_role[:scope] == User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }
                  spec_grp_and_res_usr_roles.where(role_id: user_role_role_id).where('scope = ?', User::SCOPE_MAPPING_BY_TOKEN['specified_groups']).delete_all
                else
                  spec_grp_and_res_usr_roles.where(role_id: user_role_role_id).where('scope = ? and group_id != ?', User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], user_role_arr.first.group_id).delete_all
                end
              end
            end

            # Convert all remaining specified_groups scope roles to assigned_items scope roles
            assign_restricted_scope = { scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'], group_id: nil }
            user.user_roles.where(scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups']).update_all(assign_restricted_scope)

            # Combine all specific_groups privileges to already existing restricted (privileges_adv[:res]) privileges
            # Making use of privileges in spec_g key of user privileges_adv column
            # Get current value of privileges_adv column for the user
            usr_priv = user.privileges_adv
            usr_priv[:res] = (usr_priv[:res].to_i | usr_priv[:spec_g].to_i).to_s
            # Reset specific_groups (privileges_adv[:spec_g]) privileges
            usr_priv[:spec_g] = '0'
            user.update_column(:privileges_adv, usr_priv)
            # Reset agent_groups privileges
            user.agent_groups.update_all(privileges: '0')
          end
        rescue => err
          NewRelic::Agent.notice_error(err)
        ensure
          user.clear_privilege_group_cache
        end
      end
    end
  end
end
