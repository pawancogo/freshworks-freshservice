# frozen_string_literal: true
require 'spec_helper'

describe Users::Acl::UserAclValidator, type: :service do
  include WorkspacesHelper
  include UsersHelper
  include TicketHelper
  include SolutionsHelper
  include SlaHelper
  include ClientHelper
  include GroupHelper
  # rubocop:disable  Cop/CopDisableFinder, Style/EsmEnhancementsMethodsFinder
  before_all do
    @account = Account.fetch_by_id(@account.id)
    @account.make_current
    create_base_workspaces
    workspace = Workspace.find_by(primary: true).make_current
    sla_policy_in_days(2, {workspace_id: workspace.display_id})
    @agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
    workspace_info = [{ workspace_id: Workspace.current.try(:display_id), observer_of: [], member_of: [], roles: [{ role_id: @agent_role.id }] }]
    @agent_user = add_test_esm_agent(Account.current, { workspace_info: workspace_info })
    seed_priority_matrix(workspace)
    setup_ticket_form_fields_for_workspace({ workspace_display_id: workspace.display_id })
    seed_ticket_type_data(workspace, 'it')
    @hr_workspace = create_workspace({name: 'HR WS 1'})
    sla_policy_in_days(2, {workspace_id: @hr_workspace.display_id})
  end
  # rubocop:enable  Cop/CopDisableFinder, Style/EsmEnhancementsMethodsFinder

  context 'when invlaid privilege option' do
    it 'returns false' do
      expect(
        Users::Acl::UserAclValidator.call({
          privilege: :test_priivlege,
          user: User.current
        })).to be_falsey
    end
  end

  context 'when helpdesk_action privilege passed' do
    before(:each) do
      @requester = add_new_user(Account.current)
    end

    it 'returns false when current user is requester' do
      expect(
        Users::Acl::UserAclValidator.call({
          privilege: :helpdesk_actions,
          user: @requester
        })).to be_falsey
    end

    it 'returns false when current user is nil' do
      expect(
        Users::Acl::UserAclValidator.call({
          privilege: :helpdesk_actions,
          user: nil
        })).to be_falsey
    end

    it 'returns true when current user is an agent' do
      expect(
        Users::Acl::UserAclValidator.call({
          privilege: :helpdesk_actions,
          user: @agent_user
        })).to be_truthy
    end

    it 'returns true when current user is an agent' do
      Workspace.reset_current
      expect(
        Users::Acl::UserAclValidator.call({
          privilege: :helpdesk_actions,
          user: @agent_user
        })).to be_truthy
    end
  end

  describe 'Unscoped privilge passed for restricted Workspace' do
    before_all do
      @restricted_workspace = create_workspace({name: 'Restricted HR WS 1'})
      @restricted_workspace.restricted = true
      @restricted_workspace.save
      sla_policy_in_hours(2, {workspace_id: @restricted_workspace.display_id})
      @agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
      workspace_info = [{ workspace_id: @restricted_workspace.try(:display_id), observer_of: [], member_of: [], roles: [{ role_id: @agent_role.id }] }]
      @user = add_test_esm_agent(Account.current, { workspace_info: workspace_info })
    end

    context 'when restricted_leader_access is not provided and user is part of the resticted workspace' do
      it 'return true when user has the privilege in the restricted ws' do
        expect(
        Users::Acl::UserAclValidator.call({
          privilege: :view_solutions,
          user: @user,
          workspace_id: @restricted_workspace.display_id
        })).to be_truthy
      end

      it 'return true when user has the privilege in the restricted ws' do
        expect(
        Users::Acl::UserAclValidator.call({
          privilege: :view_solutions,
          user: @user,
          object: nil,
          workspace_id: @restricted_workspace.display_id
        })).to be_truthy
      end

      it 'return true when user has the privilege in the restricted ws' do
        object = double
        expect(
        Users::Acl::UserAclValidator.call({
          privilege: :view_solutions,
          user: @user,
          object: object,
          workspace_id: @restricted_workspace.display_id
        })).to be_truthy
      end

      it 'return false when ws is not passed' do
        expect(
        Users::Acl::UserAclValidator.call({
          privilege: :view_solutions,
          user: @user
        })).to be_falsey
      end

      it 'return true when user has the privilege in the restricted ws' do
        @restricted_workspace.make_current
        expect(
        Users::Acl::UserAclValidator.call({
          privilege: :view_solutions,
          user: @user
        })).to be_truthy
      end

      it 'return false when user doesnt the privilege in the restricted ws' do
        expect(
        Users::Acl::UserAclValidator.call({
          privilege: :view_all_onboarding_requests,
          user: @user,
          workspace_id: @restricted_workspace.display_id
        })).to be_falsey
      end
    end

    context 'when restricted_leader_access is provided and user is part of the resticted workspace' do
      it 'return false when user  is leader of the ws and doesnt the privilege in the restricted ws' do
        expect(
        Users::Acl::UserAclValidator.call({
          privilege: :view_all_onboarding_requests,
          user: @user,
          restricted_leader_access: true,
          workspace_id: @restricted_workspace.display_id
        })).to be_falsey
      end

      it 'return false when user is not the leader of the ws' do
        expect(
        Users::Acl::UserAclValidator.call({
          privilege: :view_all_onboarding_requests,
          user: @user,
          restricted_leader_access: true,
          workspace_id: @restricted_workspace.display_id
        })).to be_falsey
      end

      it 'return true when user is leader of the ws and has the privilege in the restricted ws' do
        @user.workspace_privileges.where(workspace_id: @restricted_workspace.display_id).first.update(leader: true)
        expect(
        Users::Acl::UserAclValidator.call({
          privilege: :view_solutions,
          user: @user,
          restricted_leader_access: true,
          workspace_id: @restricted_workspace.display_id
        })).to be_truthy
      end

      it 'return false when user is not the leader of the ws and has the privilege in the restricted ws' do
        @user.workspace_privileges.where(workspace_id: @restricted_workspace.display_id).first.update(leader: false)
        expect(
        Users::Acl::UserAclValidator.call({
          privilege: :view_solutions,
          user: @user,
          restricted_leader_access: true,
          workspace_id: @restricted_workspace.display_id
        })).to be_falsey
      end
    end
  end

  describe 'Unscoped privilge passed with accoun level access flag' do
    context 'when user doesnt have the privilege at account level' do
      it 'returns false' do
        expect(Users::Acl::UserAclValidator.call({
          privilege: :view_all_onboarding_requests,
          user: @agent_user,
          account_level_access: true
        })).to be_falsey
      end
    end

    context 'when given privilege is not an account level privilege, but user has it in workspace level' do
      it 'returns false' do
        expect(Users::Acl::UserAclValidator.call({
          privilege: :view_solutions,
          user: @agent_user,
          account_level_access: true
        })).to be_falsey
      end
    end

    context 'when given privilege is account level privilege, but user has it in workspace level' do
      before_all do
        @account = Account.fetch_by_id(@account.id)
        @account.make_current
        Workspace.primary_workspace.make_current
        workspace = Workspace.current
        role = Role.find_by(name: SpecConstants::ACCOUNT_ADMIN)
        workspace_info = [{ workspace: workspace, observer_of: [], member_of: [], roles: [{ role_id: role.id }] }]
        add_user_to_workspace(@agent_user, workspace_info)
      end

      it 'returns false' do
        expect(Users::Acl::UserAclValidator.call({
          privilege: :manage_contacts,
          user: @agent_user,
          account_level_access: true
        })).to be_falsey
      end
    end

    context 'when given privilege is account level privilege, but user has it in account level' do
      before_all do
        @account = Account.fetch_by_id(@account.id)
        @account.make_current
        workspace = Workspace.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        role = Role.find_by(name: SpecConstants::ACCOUNT_ADMIN)
        workspace_info = [{ workspace: workspace, observer_of: [], member_of: [], roles: [{ role_id: role.id }] }]
        add_user_to_workspace(@agent_user, workspace_info)
      end

      it 'returns true' do
        expect(Users::Acl::UserAclValidator.call({
          privilege: :manage_contacts,
          user: @agent_user,
          account_level_access: true
        })).to be_truthy
      end
    end
  end

  describe 'Unscoped privilge passed and check for any workspace' do
    context 'when check_for_any_workspace flag passed with invalid privilege' do
      it 'return false when given privilege is not Unscoped' do
        expect(Users::Acl::UserAclValidator.call({
          privilege: :cancel_ticket_approvals,
          user: @agent_user,
          check_for_any_workspace: true
        })).to be_falsey
      end

      it 'return false when user dosnt have the privilege in any workspace' do
        expect(Users::Acl::UserAclValidator.call({
          privilege: :mi_create,
          user: @agent_user,
          check_for_any_workspace: true
        })).to be_falsey
      end
    end

    context 'when valid privilege passed' do
      before(:each) do
        workspace = Workspace.current
        role = Role.find_by(name: SpecConstants::SUPERVISOR)
        workspace_info = [{ workspace: workspace, observer_of: [], member_of: [], roles: [{ role_id: role.id }] }]
        add_user_to_workspace(@agent_user, workspace_info)
      end

      context 'when check_for_any_workspace passed' do
        it 'return true when user has the privilege in one of the workspaces' do
          expect(Users::Acl::UserAclValidator.call({
            privilege: :mi_create,
            user: @agent_user,
            check_for_any_workspace: true
          })).to be_truthy
        end
      end

      context 'when check_for_any_workspace and workspace id are passed' do
        it 'return true when user has the privilege in one of the workspaces' do
          expect(Users::Acl::UserAclValidator.call({
            privilege: :mi_create,
            user: @agent_user
          })).to be_truthy
        end
      end
    end
  end

  describe 'Unscoped privilge passed without any flags' do
    context 'when invalid privilege passed without workspace id' do
      before(:each) do
        workspace = Workspace.current
        roles = [Role.find_by(name: SpecConstants::SUPERVISOR)]
        remove_user_role_from_workspace(@agent_user, roles, workspace)
      end

      it 'return false when given privilege is not Unscoped' do
        expect(Users::Acl::UserAclValidator.call({
          privilege: :cancel_ticket_approvals,
          user: @agent_user,
        })).to be_falsey
      end

      it 'return false when user dosnt have the privilege in any workspace' do
        expect(Users::Acl::UserAclValidator.call({
          privilege: :mi_create,
          user: @agent_user,
        })).to be_falsey
      end
    end

    context 'when valid privilege passed' do
      before(:each) do
        @workspace = Workspace.current
        role = Role.find_by(name: SpecConstants::SUPERVISOR)
        workspace_info = [{ workspace: @workspace, observer_of: [], member_of: [], roles: [{ role_id: role.id }] }]
        add_user_to_workspace(@agent_user, workspace_info)
      end

      context 'when workspace id is passed' do
        it 'return true when user has the privilege in the workspaces' do
          expect(Users::Acl::UserAclValidator.call({
            privilege: :mi_create,
            user: @agent_user,
            workspace_id: @workspace.display_id
          })).to be_truthy
        end
      end

      context 'when workspace id is not passed but user has the privilege at global ws' do
        before_all do
          @account = Account.fetch_by_id(@account.id)
          @account.make_current
          workspace = Workspace.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
          role = Role.find_by(name: SpecConstants::ACCOUNT_ADMIN)
          workspace_info = [{ workspace: workspace, observer_of: [], member_of: [], roles: [{ role_id: role.id }] }]
          add_user_to_workspace(@agent_user, workspace_info)
        end
        it 'return true when user has the privilege in one of the workspaces' do
          expect(Users::Acl::UserAclValidator.call({
            privilege: :manage_contacts,
            user: @agent_user
          })).to be_truthy
        end
      end
    end
  end

  describe 'scoped privilge passed without any flags' do
    context 'user doesnt have the given privilege' do
      before_all do
        @account = Account.fetch_by_id(@account.id)
        @account.make_current
        workspace = Workspace.current
        global_workspace = Workspace.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        roles = [Role.find_by(name: SpecConstants::SUPERVISOR), Role.find_by(name: SpecConstants::ACCOUNT_ADMIN)]
        remove_user_role_from_workspace(@agent_user, roles, workspace)
        remove_user_role_from_workspace(@agent_user, roles, global_workspace)
      end

      it 'return false' do
        expect(Users::Acl::UserAclValidator.call({
          privilege: :cancel_ticket_approvals,
          user: @agent_user,
        })).to be_falsey
      end
    end

    describe 'scoped privilge passed for restricted Workspace' do
      before_all do
        @account = Account.fetch_by_id(@account.id)
        @account.make_current
        @restricted_workspace = Workspace.where(restricted: true).first || create_workspace
        @restricted_workspace.restricted = true
        @restricted_workspace.save
        @agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
        workspace_info = [{ workspace_id: @restricted_workspace.try(:display_id), observer_of: [], member_of: [], roles: [{ role_id: @agent_role.id }] }]
        @restricted_ws_user = add_test_esm_agent(Account.current, { workspace_info: workspace_info })
        remove_user_role_from_workspace(@agent_user, [@agent_role], @restricted_workspace)
      end

      context 'when user is not part of resticted workspace' do
        it 'return false when user is not part of the restricted workspace' do
          expect(
          Users::Acl::UserAclValidator.call({
            privilege: :forward_ticket,
            user: @agent_user,
            workspace_id: @restricted_workspace.display_id
          })).to be_falsey
        end
      end

      context 'when user is part of the resticted workspace' do
        it 'return false when user doesnt the privilege in the restricted ws' do
          expect(
          Users::Acl::UserAclValidator.call({
            privilege: :cancel_ticket_approvals,
            user: @restricted_ws_user,
            workspace_id: @restricted_workspace.display_id
          })).to be_falsey
        end

        it 'return true when user has the privilege in the restricted ws' do
          expect(
          Users::Acl::UserAclValidator.call({
            privilege: :forward_ticket,
            user: @restricted_ws_user,
            workspace_id: @restricted_workspace.display_id
          })).to be_truthy
        end
      end

      context 'when object is passed' do
        before_all do
          @account = Account.fetch_by_id(@account.id)
          @account.make_current
          @workspace = Workspace.primary_workspace.make_current
          @ticket_agent_group = @account.groups.last || create_group(@account, { workspace_id: @workspace.display_id })
          @ticket_agent_group.workspace_id = @restricted_workspace.display_id
          @ticket_agent_group.save
          @object_assigned_to_res_user = create_ticket({workspace_id: @restricted_workspace.try(:display_id), responder_id: @restricted_ws_user.id}, @ticket_agent_group)
          @object_assinged_to_agent_user = create_ticket({workspace_id: @restricted_workspace.try(:display_id), responder_id: @agent_user.id}, @ticket_agent_group)
          @object_unassigned = create_ticket({workspace_id: @restricted_workspace.try(:display_id)}, @ticket_agent_group)
        end

        context 'when user is not part of the restricted ws' do
          it 'returns false when user is not part of the restricted workspace' do
            expect(
            Users::Acl::UserAclValidator.call({
              privilege: :forward_ticket,
              user: @agent_user,
              workspace_id: @restricted_workspace.display_id,
              object: @object_assinged_to_agent_user
            })).to be_falsey
          end
        end

        context 'when user is part of the workspaces' do
          context 'role assigned to global scope' do
            it 'returns true when user is part of the restricted workspace and object is assigned to the user' do
              expect(
              Users::Acl::UserAclValidator.call({
                privilege: :forward_ticket,
                user: @agent_user,
                workspace_id: @restricted_workspace.display_id,
                object: @object_assigned_to_res_user
              })).to be_falsey
            end

            it 'returns true when user is part of the restricted workspace and object is not assigned to the user' do
              expect(
              Users::Acl::UserAclValidator.call({
                privilege: :forward_ticket,
                user: @agent_user,
                workspace_id: @restricted_workspace.display_id,
                object: @object_unassigned
              })).to be_falsey
            end
          end

          context 'role assigned to all groups scope and user is part of a agent group' do
            before_all do
              @account = Account.fetch_by_id(@account.id)
              @account.make_current
              @agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
              remove_user_role_from_workspace(@agent_user, [@agent_role], @restricted_workspace)
              workspace_info = [{ workspace: @restricted_workspace, observer_of: [], member_of: [], roles: [{ role_id: @agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }] }]
              add_user_to_workspace(@agent_user, workspace_info)
              @agent_group = Group.where.not(id: @ticket_agent_group.id).first
              @agent_user.agent.agent_groups.new(group_id: @agent_group.id, workspace_id: @restricted_workspace.try(:display_id)).save
            end

            it 'returns false when the object assigned to a group that user is not part of' do
              expect(
              Users::Acl::UserAclValidator.call({
                privilege: :forward_ticket,
                user: @agent_user,
                workspace_id: @restricted_workspace.display_id,
                object: @object_assinged_to_agent_user
              })).to be_falsey
            end

            context 'when user and object are assigned to same group' do
              before_all do
                @account = Account.fetch_by_id(@account.id)
                @account.make_current
                @agent_user.agent.agent_groups.new(group_id: @object_assinged_to_agent_user.group_id, workspace_id: @restricted_workspace.display_id).save
                @object_assinged_to_agent_user.responder_id = @agent_user.id
                @object_assinged_to_agent_user.save_ticket
              end

              it 'returns true when the object assigned to a group that user is part of' do
                expect(
                Users::Acl::UserAclValidator.call({
                  privilege: :manage_ci,
                  user: @agent_user,
                  workspace_id: @restricted_workspace.display_id,
                  object: @object_assinged_to_agent_user
                })).to be_truthy
              end
            end
          end

          context 'role assigned to specific groups scope and ' do
            before_all do
              @account = Account.fetch_by_id(@account.id)
              @account.make_current
              @agent_user.agent_groups.where(workspace_id: @restricted_workspace.display_id).destroy_all
              @agent_user.agent_groups.reload
              @agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
              remove_user_role_from_workspace(@agent_user, [@agent_role], @restricted_workspace)
              workspace_info = [{ workspace: @restricted_workspace, observer_of: [], member_of: [], roles: [{ role_id: @agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: @object_assigned_to_res_user.group_id }] }]
              add_user_to_workspace(@agent_user, workspace_info)
            end
            context 'the object assigned to a group that user is not part of' do
              it 'returns false' do
                expect(
                Users::Acl::UserAclValidator.call({
                  privilege: :forward_ticket,
                  user: @agent_user,
                  workspace_id: @restricted_workspace.display_id,
                  object: @object_assigned_to_res_user
                })).to be_falsey
              end
            end

            context 'the object assigned to a group that user is not part of and object assigned to the user' do
              before_all do
                @account = Account.fetch_by_id(@account.id)
                @account.make_current
                @agent_user.agent.agent_groups.new(group_id: @object_assigned_to_res_user.group_id, workspace_id: @restricted_workspace.display_id).save
                @object_assigned_to_res_user.responder_id = @agent_user.id
                @object_assigned_to_res_user.save_ticket
              end

              after do
                @object_assigned_to_res_user.responder_id = @restricted_ws_user.id
                @object_assigned_to_res_user.save_ticket
              end

              it 'returns true' do
                expect(
                Users::Acl::UserAclValidator.call({
                  privilege: :forward_ticket,
                  user: @agent_user,
                  workspace_id: @restricted_workspace.display_id,
                  object: @object_assigned_to_res_user
                })).to be_truthy
              end
            end

            context 'the object assigned to a group that user doesnt have the permission in the group scope' do
              before_all do
                @account = Account.fetch_by_id(@account.id)
                @account.make_current
                remove_user_role_from_workspace(@agent_user, [@agent_role], @restricted_workspace)
                @agent_role = @account.roles.find_by(name: 'Business Agent')
                workspace_info = [{ workspace: @restricted_workspace, observer_of: [], member_of: [], roles: [{ role_id: @agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: @object_assigned_to_res_user.group_id }] }]
                add_user_to_workspace(@agent_user, workspace_info)
              end

              after do
                remove_user_role_from_workspace(@agent_user, [@agent_role], @restricted_workspace)
                workspace_info = [{ workspace: @restricted_workspace, observer_of: [], member_of: [], roles: [{ role_id: @agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: @object_assigned_to_res_user.group_id }] }]
                add_user_to_workspace(@agent_user, workspace_info)
              end

              it 'returns false' do
                expect(
                Users::Acl::UserAclValidator.call({
                  privilege: :forward_ticket,
                  user: @agent_user,
                  restricted_leader_access: true,
                  workspace_id: @restricted_workspace.display_id,
                  object: @object_assigned_to_res_user
                })).to be_falsey
              end

              it 'returns false' do
                allow_any_instance_of(User).to receive(:privileged_workspaces_cache).and_return([])
                expect(
                Users::Acl::UserAclValidator.call({
                  privilege: :view_all_onboarding_requests,
                  user: @agent_user,
                  restricted_leader_access: true,
                  workspace_id: @restricted_workspace.display_id,
                  object: @object_assigned_to_res_user
                })).to be_falsey
              end
            end

            context 'the object assigned to a group that user is part of' do
              before_all do
                @account = Account.fetch_by_id(@account.id)
                @account.make_current
                @agent_user.agent.agent_groups.destroy_all
                @agent_user.agent.agent_groups.new(group_id: @object_assigned_to_res_user.group_id, workspace_id: @restricted_workspace.display_id).save
                workspace_info = [{ workspace: @restricted_workspace, observer_of: [], member_of: [], roles: [{ role_id: @agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: @object_assigned_to_res_user.group_id }] }]
                add_user_to_workspace(@agent_user, workspace_info)
                populate_agent_group_privileges(@agent_user, @restricted_workspace, @agent_user.user_roles.where(group_id: @object_assigned_to_res_user.group_id), @object_assigned_to_res_user.group_id)
              end

              after do
                @agent_user.agent_groups.where(group_id: @object_assigned_to_res_user.group_id, workspace_id: @restricted_workspace.display_id).destroy_all
              end

              it 'returns true' do
                expect(
                Users::Acl::UserAclValidator.call({
                  privilege: :forward_ticket,
                  user: @agent_user,
                  workspace_id: @restricted_workspace.display_id,
                  object: @object_assigned_to_res_user
                })).to be_truthy
              end
            end
          end

          context 'role assigned to assigned item scope' do
            before_all do
              @account = Account.fetch_by_id(@account.id)
              @account.make_current
              @agent_user.agent_groups.where(workspace_id: @restricted_workspace.display_id).destroy_all
              @agent_user.agent_groups.reload
              @agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
              remove_user_role_from_workspace(@agent_user, [@agent_role], @restricted_workspace)
              workspace_info = [{ workspace: @restricted_workspace, observer_of: [], member_of: [], roles: [{ role_id: @agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }] }]
              add_user_to_workspace(@agent_user, workspace_info)
            end

            context 'object is not assigned to the given user' do
              it 'returns false' do
                expect(
                  Users::Acl::UserAclValidator.call({
                    privilege: :forward_ticket,
                    user: @agent_user,
                    workspace_id: @restricted_workspace.display_id,
                    object: @object_assigned_to_res_user
                  })).to be_falsey
              end
            end

            context 'object is assigned to the given user' do
              before_all do
                @account = Account.fetch_by_id(@account.id)
                @account.make_current
                @agent_user.agent.agent_groups.new(group_id: @object_assigned_to_res_user.group_id, workspace_id: @restricted_workspace.display_id).save
                @object_assigned_to_res_user.responder_id = @agent_user.id
                @object_assigned_to_res_user.save_ticket
              end

              after do
                @object_assigned_to_res_user.responder_id = @restricted_ws_user.id
                @object_assigned_to_res_user.save_ticket
              end

              it 'returns true' do
                expect(
                  Users::Acl::UserAclValidator.call({
                    privilege: :forward_ticket,
                    user: @agent_user,
                    workspace_id: @restricted_workspace.display_id,
                    object: @object_assigned_to_res_user
                  })).to be_truthy
              end
            end
          end
        end
      end
    end

    context 'when non-restricted workspace passed and ' do
      before_all do
        @account = Account.fetch_by_id(@account.id)
        @account.make_current
        @workspace = Workspace.primary_workspace.make_current
        agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
        workspace_info = [{ workspace_id: @hr_workspace.try(:display_id), observer_of: [], member_of: [], roles: [{ role_id: agent_role.id }] }]
        @hr_agent_user = add_test_esm_agent(Account.current, { workspace_info: workspace_info })
      end

      context 'user has the privilege at global scope in the current workspace' do
        before_all do
          @account = Account.fetch_by_id(@account.id)
          @account.make_current
          role = Role.find_by(name: SpecConstants::SUPERVISOR)
          workspace_info = [{ workspace: @workspace, observer_of: [], member_of: [], roles: [{ role_id: role.id }] }]
          add_user_to_workspace(@agent_user, workspace_info)
        end
        it 'return true' do
          expect(Users::Acl::UserAclValidator.call({
            privilege: :cancel_ticket_approvals,
            user: @agent_user,
          })).to be_truthy
        end
      end

      context 'object is passed' do
        before_all do
          @account = Account.fetch_by_id(@account.id)
          @account.make_current
          Workspace.primary_workspace.make_current
          @ticket_agent_group_hr = @account.groups.last || create_group(@account, { workspace_id: @hr_workspace.display_id })
          @ticket_agent_group_hr.workspace_id = @hr_workspace.display_id
          @ticket_agent_group_hr.save
          @ticket_agent_group_it = @account.groups.where.not(id: @ticket_agent_group_hr).last || create_group(@account, { workspace_id: @workspace.display_id })
          @ticket_agent_group_it.workspace_id = @workspace.display_id
          @ticket_agent_group_it.save
          @object_assigned_to_non_mem_ws = create_ticket({workspace_id: @hr_workspace.try(:display_id), responder_id: @hr_agent_user.id }, @ticket_agent_group_hr)
          @object_assinged_to_agent_user = create_ticket({workspace_id: @workspace.try(:display_id), responder_id: @agent_user.id }, @ticket_agent_group_it)
          @object_unassigned = create_ticket({workspace_id: @workspace.try(:display_id)})
        end
        context 'role assigned to global scope' do
          it "returns true when user is not part of the workspace that passed but part of the object's workspace" do # cases like: move_workspace
            expect(
            Users::Acl::UserAclValidator.call({
              privilege: :forward_ticket,
              user: @agent_user,
              workspace_id: @hr_workspace.display_id,
              object: @object_assinged_to_agent_user
            })).to be_truthy
          end

          it 'returns true when user is part of the workspace and object is assigned to the user' do
            expect(
            Users::Acl::UserAclValidator.call({
              privilege: :forward_ticket,
              user: @hr_agent_user,
              workspace_id: @workspace.display_id,
              object: @object_assigned_to_non_mem_ws
            })).to be_truthy
          end

          it 'returns true when user is part of the workspace and object is not assigned to the user' do
            expect(
            Users::Acl::UserAclValidator.call({
              privilege: :forward_ticket,
              user: @agent_user,
              workspace_id: @workspace.display_id,
              object: @object_unassigned
            })).to be_truthy
          end
        end
        context 'role assigned to all groups scope' do
          before_all do
            @agent_user.agent_groups.where(workspace_id: @workspace.display_id).destroy_all
            @agent_user.agent_groups.reload
            @agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
            remove_user_role_from_workspace(@agent_user, [@agent_role], @workspace)
            workspace_info = [{ workspace: @workspace, observer_of: [], member_of: [], roles: [{ role_id: @agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }] }]
            add_user_to_workspace(@agent_user, workspace_info)
          end
          context 'when the object assigned to a group that user is not part of' do
            it 'returns false' do
              expect(
                Users::Acl::UserAclValidator.call({
                  privilege: :forward_ticket,
                  user: @hr_agent_user,
                  workspace_id: @workspace.display_id,
                  object: @object_assigned_to_agent_user
                })).to be_falsey
            end
          end

          context 'when the object assigned to a group that user is not part of and object assigned to the user' do
            before_all do
              @agent_user.agent.agent_groups.new(group_id: @object_assigned_to_non_mem_ws.group_id, workspace_id: @workspace.display_id).save
              @object_assigned_to_non_mem_ws.update_columns({responder_id: @agent_user.id, workspace_id: @workspace.display_id })
            end

            after do
              @agent_user.agent_groups.where(group_id: @object_assigned_to_non_mem_ws.group_id, workspace_id: @workspace.display_id).destroy_all
              @object_assigned_to_non_mem_ws.update({responder_id: @hr_agent_user.id, workspace_id: @hr_workspace.display_id, group_id: @ticket_agent_group_hr.id})
            end

            it 'returns true' do
              expect(
                Users::Acl::UserAclValidator.call({
                  privilege: :forward_ticket,
                  user: @agent_user,
                  workspace_id: @workspace.display_id,
                  object: @object_assigned_to_non_mem_ws
                })).to be_truthy
            end
          end

          context 'when the object assigned to a group that user is part of' do
            it 'returns true' do
              expect(
                Users::Acl::UserAclValidator.call({
                  privilege: :forward_ticket,
                  user: @agent_user,
                  workspace_id: @workspace.display_id,
                  object: @object_assigned_to_agent_user
                })).to be_truthy
            end
          end
        end

        context 'role assigned to specific groups scope' do
          before_all do
            @agent_user.agent_groups.where(workspace_id: @hr_workspace.display_id).destroy_all
            @agent_user.agent_groups.reload
            @agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
            remove_user_role_from_workspace(@agent_user, [@agent_role], @hr_workspace)
            workspace_info = [{ workspace: @hr_workspace, observer_of: [], member_of: [], roles: [{ role_id: @agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: @object_assigned_to_non_mem_ws.group_id }] }]
            add_user_to_workspace(@agent_user, workspace_info)
          end
          context 'the object assigned to a group that user is not part of' do
            it 'returns false' do
              expect(
                Users::Acl::UserAclValidator.call({
                  privilege: :forward_ticket,
                  user: @agent_user,
                  workspace_id: @hr_workspace.display_id,
                  object: @object_assigned_to_non_mem_ws
                })).to be_falsey
            end
          end

          context 'the object assigned to a group that user is not part of and object assigned to the user' do
            before_all do
              @agent_user.agent.agent_groups.new(group_id: @object_assigned_to_non_mem_ws.group_id, workspace_id: @hr_workspace.display_id).save
              @object_assigned_to_non_mem_ws.responder_id = @agent_user.id
              @object_assigned_to_non_mem_ws.save_ticket
            end

            after do
              @object_assigned_to_non_mem_ws.responder_id = @hr_agent_user.id
              @object_assigned_to_non_mem_ws.save_ticket
            end

            it 'returns true' do
              expect(
                Users::Acl::UserAclValidator.call({
                  privilege: :forward_ticket,
                  user: @agent_user,
                  workspace_id: @hr_workspace.display_id,
                  object: @object_assigned_to_non_mem_ws
                })).to be_truthy
            end
          end

          context 'the object assigned to a group that user is part of' do
            before_all do
              @agent_user.agent.agent_groups.reload
              @agent_user.agent.agent_groups.destroy_all
              @agent_user.agent.agent_groups.new(group_id: @object_assigned_to_non_mem_ws.group_id, workspace_id: @hr_workspace.display_id).save
              workspace_info = [{ workspace: @hr_workspace, observer_of: [], member_of: [], roles: [{ role_id: @agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: @object_assigned_to_non_mem_ws.group_id }] }]
              add_user_to_workspace(@agent_user, workspace_info)
              populate_agent_group_privileges(@agent_user, @hr_workspace, @agent_user.user_roles.where(group_id: @object_assigned_to_non_mem_ws.group_id), @object_assigned_to_non_mem_ws.group_id)
            end

            after do
              @agent_user.agent_groups.where(group_id: @object_assigned_to_non_mem_ws.group_id, workspace_id: @hr_workspace.display_id).destroy_all
              @object_assigned_to_non_mem_ws.responder_id = @hr_agent_user.id
              @object_assigned_to_non_mem_ws.save_ticket
            end

            it 'returns true' do
              expect(
                Users::Acl::UserAclValidator.call({
                  privilege: :forward_ticket,
                  user: @agent_user,
                  workspace_id: @hr_workspace.display_id,
                  object: @object_assigned_to_non_mem_ws
                })).to be_truthy
            end
          end

          context 'the object is Solution Article, ' do
            before_all do
              @agent_user.make_current
              @folder_group = @ticket_agent_group_hr
              workspace_info = [{ workspace: @hr_workspace, observer_of: [], member_of: [], roles: [{ role_id: @agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"]}] }]
              add_user_to_workspace(@agent_user, workspace_info)
              solution_category = create_category( {name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", is_default: false, workspace_id: @hr_workspace.display_id} )
              solution_folder = create_folder( {name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", visibility: 1,
                category_id: solution_category.id,
                managing_group_folder_attributes:  { group_ids: ["#{@folder_group.id}"], access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups] },
                group_folder_attributes: { group_ids: ["#{@folder_group.id}"], access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups] },
                workspace_id: @hr_workspace.display_id
              })
              solution_folder.reload
              @solution_article = create_article({title: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", folder_id: solution_folder.id,
                user_id: @agent.id, status: "2", art_type: "1", workspace_id: @hr_workspace.display_id })
            end

            context 'Article folder assigned to a group that user is not part of,' do
              before_all do
                @agent_user.agent.agent_groups.destroy_all
                @agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
                remove_user_role_from_workspace(@agent_user, [@agent_role], @hr_workspace)
                workspace_info = [{ workspace: @hr_workspace, observer_of: [], member_of: [], roles: [{ role_id: @agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: @ticket_agent_group_it.id}] }]
                add_user_to_workspace(@agent_user, workspace_info)
                @agent_user.clear_privilege_groups_esm_cache
              end

              after do
                @agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
                remove_user_role_from_workspace(@agent_user, [@agent_role], @hr_workspace)
                populate_agent_group_privileges(@agent_user, @hr_workspace, @agent_user.user_roles.where(group_id: @folder_group.id), @folder_group.id)
              end

              it 'returns false'do
                expect(
                 Users::Acl::UserAclValidator.call({
                    privilege: :forward_ticket,
                    user: @agent_user,
                    workspace_id: @hr_workspace.display_id,
                    object: @solution_article
                  })).to be_falsey
              end
            end

            context 'Article folder assigned to a group that user is part of,' do
              before_all do
                @agent_user.agent.agent_groups.new(group_id: @folder_group.id, workspace_id: @hr_workspace.display_id).save
                workspace_info = [{ workspace: @hr_workspace, observer_of: [], member_of: [], roles: [{ role_id: @agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: @folder_group.id}] }]
                add_user_to_workspace(@agent_user, workspace_info)
                populate_agent_group_privileges(@agent_user, @hr_workspace, @agent_user.user_roles.where(group_id: @folder_group.id), @folder_group.id)
                @solution_article.workspace_id = @hr_workspace.id
                @solution_article.save
              end

              it 'returns true'do
                expect(
                  Users::Acl::UserAclValidator.call({
                    privilege: :forward_ticket,
                    user: @agent_user,
                    workspace_id: @hr_workspace.display_id,
                    object: @solution_article
                  })).to be_truthy
              end

              it 'returns true when managing_group_folder returns empty'do
                allow_any_instance_of(Solution::Folder).to receive(:managing_group_folder).and_return(nil)
                expect(
                  Users::Acl::UserAclValidator.call({
                    privilege: :forward_ticket,
                    user: @agent_user,
                    workspace_id: @hr_workspace.display_id,
                    object: @solution_article
                  })).to be_truthy
              end
            end

            context 'User has access at global scope' do
              before_all do
                @agent_user.agent.agent_groups.new(group_id: @folder_group.id, workspace_id: @hr_workspace.display_id).save
                workspace_info = [{ workspace: @hr_workspace, observer_of: [], member_of: [], roles: [{ role_id: @agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"], group_id: @folder_group.id}] }]
                add_user_to_workspace(@agent_user, workspace_info)
                populate_agent_group_privileges(@agent_user, @hr_workspace, @agent_user.user_roles.where(group_id: @folder_group.id), @folder_group.id)
                @solution_article.workspace_id = @hr_workspace.id
                @solution_article.save
              end

              it 'returns true'do
                expect(
                  Users::Acl::UserAclValidator.call({
                    privilege: :forward_ticket,
                    user: @agent_user,
                    workspace_id: @hr_workspace.display_id,
                    object: @solution_article
                  })).to be_truthy
              end
            end
          end
        end

        context 'role assigned to specific item scope' do
          before_all do
            @agent_user.agent_groups.where(workspace_id: @hr_workspace.display_id).destroy_all
            @agent_user.agent_groups.reload
            @agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
            remove_user_role_from_workspace(@agent_user, [@agent_role], @hr_workspace)
            workspace_info = [{ workspace: @hr_workspace, observer_of: [], member_of: [], roles: [{ role_id: @agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"], group_id: @object_assigned_to_non_mem_ws.group_id }] }]
            add_user_to_workspace(@agent_user, workspace_info)
          end

          context 'object is not assigned to the given user' do
            it 'returns false' do
              expect(
                Users::Acl::UserAclValidator.call({
                  privilege: :forward_ticket,
                  user: @agent_user,
                  workspace_id: @hr_workspace.display_id,
                  object: @object_assigned_to_non_mem_ws
                })).to be_falsey
            end

            it 'returns true' do
              object = double
              expect(
                Users::Acl::UserAclValidator.call({
                  privilege: :forward_ticket,
                  user: @agent_user,
                  workspace_id: @hr_workspace.display_id,
                  object: object
                })).to be_truthy
            end
          end

          context 'object is assigned to the user' do
            before_all do
              @agent_user.agent.agent_groups.new(group_id: @ticket_agent_group_hr.id, workspace_id: @hr_workspace.display_id).save
              @object_assigned_to_non_mem_ws.responder_id = @agent_user.id
              @object_assigned_to_non_mem_ws.save_ticket
            end

            after do
              @object_assigned_to_non_mem_ws.responder_id = @hr_agent_user.id
              @object_assigned_to_non_mem_ws.save_ticket
            end

            it 'returns true' do
              expect(
                Users::Acl::UserAclValidator.call({
                  privilege: :forward_ticket,
                  user: @agent_user,
                  workspace_id: @hr_workspace.display_id,
                  object: @object_assigned_to_non_mem_ws
                })).to be_truthy
            end
          end
        end
      end
    end
  end

  describe 'when account is MSP', account_mode: :msp do
    let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
    let(:client) { create_client }
    let(:it_agent_role) { @account.roles.find_by(name: Itil::RolesConstants::IT_AGENT_ROLE_NAME) }
    let(:it_supervisor_role) { @account.roles.find_by(name: Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME) }
    let(:group) { create_group(@account, { workspace_id: global_workspace_id }) }
    let(:ticket) { create_ticket({workspace_id: client.display_id}) }

    context 'when msp_client_acl is enabled' do
      before do
        @account.enable_msp_client_acl!
      end

      after do
        @account.clear_msp_client_acl!
      end

      context 'when user has access to all clients' do
        let(:user_role_attributes) do
          [
            { role_id: it_supervisor_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: scope }
          ]
        end

        let!(:user) { add_agent(@account, { role: it_supervisor_role.id, user_roles_attributes: user_role_attributes, group_id: group_id }) }
        let(:group_id) { nil }

        context 'when scope is entire_helpdesk' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

          it 'returns true' do
            expect(
              Users::Acl::UserAclValidator.call({
                privilege: :manage_tickets,
                user: user,
                workspace_id: client.display_id,
                object: ticket
              })).to be_truthy
          end

          context 'when the entity is global' do
            let(:category) { create_category({workspace_id: global_workspace_id}) }
            it 'returns true' do
              expect(
                Users::Acl::UserAclValidator.call({
                  privilege: :publish_solution,
                  user: user,
                  workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
                  object: category
                })).to be_truthy
            end
          end
        end

        context 'when scope is specified_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
          let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
          let(:group_id) { group.id }

          it 'returns true' do
            expect(
              Users::Acl::UserAclValidator.call({
                privilege: :manage_tickets,
                user: user,
                workspace_id: client.display_id,
                object: ticket
              })).to be_truthy
          end

          context 'when group is not assigned to the ticket' do
            let(:ticket) { create_ticket({workspace_id: client.display_id}) }

            it 'returns false' do
              expect(
                Users::Acl::UserAclValidator.call({
                  privilege: :manage_tickets,
                  user: user,
                  workspace_id: client.display_id,
                  object: ticket
                })).to be_falsey
            end
          end
        end

        context 'when scope is assigned_items' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
          let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

          it 'returns true' do
            expect(
              Users::Acl::UserAclValidator.call({
                privilege: :manage_tickets,
                user: user,
                workspace_id: client.display_id,
                object: ticket
              })).to be_truthy
          end

          context 'when responder is not assigned to the ticket' do
            let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: nil}) }

            it 'returns false' do
              expect(
                Users::Acl::UserAclValidator.call({
                  privilege: :manage_tickets,
                  user: user,
                  workspace_id: client.display_id,
                  object: ticket
                })).to be_falsey
            end
          end
        end

        context 'when scope is member_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
          let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
          let(:group_id) { group.id }

          it 'returns true' do
            expect(
              Users::Acl::UserAclValidator.call({
                privilege: :manage_tickets,
                user: user,
                workspace_id: client.display_id,
                object: ticket
              })).to be_truthy
          end

          context 'when group is not assigned to the ticket' do
            let(:ticket) { create_ticket({workspace_id: client.display_id}) }

            it 'returns false' do
              expect(
                Users::Acl::UserAclValidator.call({
                  privilege: :manage_tickets,
                  user: user,
                  workspace_id: client.display_id,
                  object: ticket
                })).to be_falsey
            end
          end
        end
      end

      context 'when user has access to specific client' do
        let(:user_role_attributes) do
          [
            { role_id: it_supervisor_role.id, workspace_id: client.display_id, assignment_scope: scope }
          ]
        end

        let!(:user) { add_agent(@account, { role: it_supervisor_role.id, user_roles_attributes: user_role_attributes, group_id: group_id, workspace_info: workspace_info }) }
        let(:group_id) { nil }
        let(:workspace_info) { [] }

        context 'when scope is entire_helpdesk' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

          it 'returns true' do
            expect(
              Users::Acl::UserAclValidator.call({
                privilege: :manage_tickets,
                user: user,
                workspace_id: client.display_id,
                object: ticket
              })).to be_truthy
          end
        end

        context 'when scope is specified_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
          let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
          let(:group_id) { group.id }

          it 'returns true' do
            expect(
              Users::Acl::UserAclValidator.call({
                privilege: :manage_tickets,

                user: user,
                workspace_id: client.display_id,
                object: ticket
              })).to be_truthy
          end

          context 'when group is not assigned to the ticket' do
            let(:ticket) { create_ticket({workspace_id: client.display_id}) }
            let(:workspace_info) do
              [
                {
                  workspace_id: client.display_id,
                  observer_of: [],
                  member_of: [group_id],
                  roles: [{ role_id: it_supervisor_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: group_id }]
                }
              ]
            end

            it 'returns false' do
              expect(
                Users::Acl::UserAclValidator.call({
                  privilege: :manage_tickets,
                  user: user,
                  workspace_id: client.display_id,
                  object: ticket
                })).to be_falsey
            end
          end
        end

        context 'when scope is assigned_items' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
          let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

          it 'returns true' do
            expect(
              Users::Acl::UserAclValidator.call({
                privilege: :manage_tickets,

                user: user,
                workspace_id: client.display_id,
                object: ticket
              })).to be_truthy
          end

          context 'when responder is not assigned to the ticket' do
            let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: nil}) }

            it 'returns false' do
              expect(
                Users::Acl::UserAclValidator.call({
                  privilege: :manage_tickets,
                  user: user,
                  workspace_id: client.display_id,
                  object: ticket
                })).to be_falsey
            end
          end
        end

        context 'when scope is member_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
          let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
          let(:group_id) { group.id }

          it 'returns true' do
            expect(
              Users::Acl::UserAclValidator.call({
                privilege: :manage_tickets,
                user: user,
                workspace_id: client.display_id,
                object: ticket
              })).to be_truthy
          end

          context 'when group is not assigned to the ticket' do
            let(:ticket) { create_ticket({workspace_id: client.display_id}) }

            it 'returns false' do
              expect(
                Users::Acl::UserAclValidator.call({
                  privilege: :manage_tickets,
                  user: user,
                  workspace_id: client.display_id,
                  object: ticket
                })).to be_falsey
            end
          end
        end
      end

      context 'when user has access to both specific client and all clients' do
        let(:user_role_attributes) do
          [
            { role_id: it_supervisor_role.id, workspace_id: client.display_id, assignment_scope: scope },
            { role_id: it_agent_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: scope }
          ]
        end

        let!(:user) { add_agent(@account, { role: it_supervisor_role.id, user_roles_attributes: user_role_attributes, group_id: group_id }) }
        let(:group_id) { nil }

        context 'when scope is entire_helpdesk' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

          it 'returns true' do
            expect(
             Users::Acl::UserAclValidator.call({
                privilege: :manage_tickets,
                user: user,
                workspace_id: client.display_id,
                object: ticket
              })).to be_truthy
          end
        end

        context 'when scope is specified_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
          let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
          let(:group_id) { group.id }

          it 'returns true' do
            expect(
             Users::Acl::UserAclValidator.call({
                privilege: :manage_tickets,
                user: user,
                workspace_id: client.display_id,
                object: ticket
              })).to be_truthy
          end

          context 'when group is not assigned to the ticket' do
            let(:ticket) { create_ticket({workspace_id: client.display_id}) }

            it 'returns false' do
              expect(
               Users::Acl::UserAclValidator.call({
                  privilege: :manage_tickets,
                  user: user,
                  workspace_id: client.display_id,
                  object: ticket
                })).to be_falsey
            end
          end
        end

        context 'when scope is assigned_items' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
          let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

          it 'returns true' do
            expect(
             Users::Acl::UserAclValidator.call({
                privilege: :manage_tickets,
                user: user,
                workspace_id: client.display_id,
                object: ticket
              })).to be_truthy
          end

          context 'when responder is not assigned to the ticket' do
            let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: nil}) }

            it 'returns false' do
              expect(
               Users::Acl::UserAclValidator.call({
                  privilege: :manage_tickets,
                  user: user,
                  workspace_id: client.display_id,
                  object: ticket
                })).to be_falsey
            end
          end
        end

        context 'when scope is member_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
          let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
          let(:group_id) { group.id }

          it 'returns true' do
            expect(
             Users::Acl::UserAclValidator.call({
                privilege: :manage_tickets,
                user: user,
                workspace_id: client.display_id,
                object: ticket
              })).to be_truthy
          end

          context 'when group is not assigned to the ticket' do
            let(:ticket) { create_ticket({workspace_id: client.display_id}) }

            it 'returns false' do
              expect(
               Users::Acl::UserAclValidator.call({
                  privilege: :manage_tickets,
                  user: user,
                  workspace_id: client.display_id,
                  object: ticket
                })).to be_falsey
            end
          end
        end
      end

      context 'when user has access to a different client' do
        let(:new_client) { create_client }
        let(:user_role_attributes) do
          [
            { role_id: it_supervisor_role.id, workspace_id: new_client.display_id, assignment_scope: scope }
          ]
        end
        let!(:user) { add_agent(@account, { role: it_supervisor_role.id, user_roles_attributes: user_role_attributes, group_id: group_id }) }
        let(:group_id) { nil }

        context 'when scope is entire_helpdesk' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

          it 'returns false' do
            expect(
             Users::Acl::UserAclValidator.call({
                privilege: :manage_tickets,
                user: user,
                workspace_id: new_client.display_id,
                object: ticket
              })).to be_falsey
          end
        end

        context 'when scope is specified_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
          let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
          let(:group_id) { group.id }

          it 'returns false' do
            expect(
             Users::Acl::UserAclValidator.call({
                privilege: :manage_tickets,
                user: user,
                workspace_id: new_client.display_id,
                object: ticket
              })).to be_falsey
          end
        end

        context 'when scope is assigned_items' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
          let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

          it 'returns false' do
            expect(
             Users::Acl::UserAclValidator.call({
                privilege: :manage_tickets,
                user: user,
                workspace_id: new_client.display_id,
                object: ticket
              })).to be_falsey
          end
        end

        context 'when scope is member_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
          let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
          let(:group_id) { group.id }

          it 'returns false' do
            expect(
             Users::Acl::UserAclValidator.call({
                privilege: :manage_tickets,
                user: user,
                workspace_id: new_client.display_id,
                object: ticket
              })).to be_falsey
          end
        end
      end
    end
  end
end
