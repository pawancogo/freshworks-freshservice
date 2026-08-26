# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('spec/lib/data_version/model_spec.rb')

RSpec.describe AgentGroup, type: :model do
  include UsersHelper
  include GroupHelper

  context '#account-data-version' do
    it_should_behave_like :AccountDataVersion, :agent_groups
  end

  let(:user) { add_new_user(@account) }
  let(:group) { create_group(@account, { name: Faker::Name.name, ocs_schedule_id: Faker::Number.number(digits: 2) }) }
  let(:non_ocs_group) { create_group(@account, { name: Faker::Name.name }) }
  let(:agent_group) { group.agent_groups.create(user_id: user.id, group_id: group.id) }
  let(:non_ocs_agent_group) { non_ocs_group.agent_groups.create(user_id: user.id, group_id: non_ocs_group.id) }

  describe '#update_ocs_user_group when observer becomes member' do
    it 'enqueues UpdateUser job if observer becomes member and user is in sync with ocs' do
      agent_group.reload && user.reload # this seeds users to group as let variables are lazy loaded
      allow_any_instance_of(User).to receive(:ocs_in_sync?).and_return(true)
      expect(Ocs::Worker::UpdateUser).to receive(:enqueue).with(UserBlueprint.render_as_hash(user, view: :ocs_internal)).and_call_original
      agent_group.update(observer: 0)
    end

    it 'enqueues UpdateUser job if observer becomes member and user is not in sync with ocs' do
      agent_group.reload && user.reload # this seeds users to group as let variables are lazy loaded
      allow_any_instance_of(User).to receive(:ocs_in_sync?).and_return(false)
      expect(Ocs::Worker::UpdateUser).not_to receive(:enqueue).with(UserBlueprint.render_as_hash(user, view: :ocs_internal))
      agent_group.update(observer: 0)
    end
  end

  describe '#should_remove_from_ocs_rosters' do
    context 'when group has a schedule and user is in sync with ocs' do
      it 'removes ocs_roster if action is updated and when observer is true' do
        allow_any_instance_of(User).to receive(:ocs_in_sync?).and_return(true)
        allow_any_instance_of(described_class).to receive(:observer).and_return(true)
        expect(Ocs::Worker::UpdateSchedule).to receive(:enqueue).with({schedule_id: agent_group.group.ocs_schedule_id, user_removed: user.id, action: :remove_agent}).and_call_original
        agent_group.update(updated_at: Time.zone.now)
      end

      it 'does not remove ocs_roster if action is updated and observer is false' do
        allow_any_instance_of(User).to receive(:ocs_in_sync?).and_return(true)
        allow(agent_group).to receive(:observer).and_return(false)
        expect(Ocs::Worker::UpdateSchedule).not_to receive(:enqueue).with({schedule_id: agent_group.group.ocs_schedule_id, user_removed: user.id, action: :remove_agent})
        agent_group.update(updated_at: Time.zone.now)
      end
    end

    context 'does not remove when group does not have a schedule' do
      it 'does not remove ocs_roster' do
        expect(non_ocs_agent_group).not_to receive(:remove_from_ocs_rosters)
        non_ocs_agent_group.update(updated_at: Time.zone.now)
      end
    end

    context 'when group is having a schedule but user is not sync' do
      it 'does not remove ocs_roster' do
        allow_any_instance_of(User).to receive(:ocs_in_sync?).and_return(false)
        expect(Ocs::Worker::UpdateSchedule).not_to receive(:enqueue).with({schedule_id: agent_group.group.ocs_schedule_id, user_removed: user.id, action: :remove_agent})
        agent_group.update(updated_at: Time.zone.now)
      end
    end
  end

  context 'clear user group cache' do
    it 'clear cache during ag group privilege update' do

      group = create_group(@account)
      user = @account.agents.last.user
      ag_grp = AgentGroup.create(account_id: @account.id, group_id: group.id, user_id: user.id)
      ag_grp.privileges = 41542177822497161823266296249189521
      expect_any_instance_of(User).to receive(:clear_privilege_groups_esm_cache).with(no_args)
      ag_grp.save!
    end
    it 'should not clear cache if privileges is not update' do

      group = create_group(@account)
      user = @account.agents.last.user
      ag_grp = AgentGroup.create(account_id: @account.id, group_id: group.id, user_id: user.id)
      ag_grp.observer = user.id
      expect_any_instance_of(User).not_to receive(:clear_privilege_groups_esm_cache).with(no_args)
      ag_grp.save!
    end
  end

  describe '#clear_group_members_count_cache' do
    it 'clears current and previous group cache when group_id changed' do
      group1 = create_group(@account)
      group2 = create_group(@account)
      user = add_new_user(@account)
      ag_grp = AgentGroup.create(account_id: @account.id, group_id: group1.id, user_id: user.id, workspace_id: group1.workspace_id)

      expect(group2).to receive(:clear_members_count_cache)
      expect(group1).to receive(:clear_members_count_cache)
      allow(ag_grp).to receive(:group).and_return(group2)
      allow(ag_grp).to receive(:saved_change_to_group_id?).and_return(true)
      allow(ag_grp).to receive(:saved_change_to_group_id).and_return([group1.id, group2.id])
      allow(Group).to receive(:find_by).with(id: group1.id, account_id: @account.id).and_return(group1)

      ag_grp.send(:clear_group_members_count_cache)
    end

    it 'clears only current group cache when group_id did not change' do
      group = create_group(@account)
      user = add_new_user(@account)
      ag_grp = AgentGroup.create(account_id: @account.id, group_id: group.id, user_id: user.id, workspace_id: group.workspace_id)

      expect(group).to receive(:clear_members_count_cache)
      expect(Group).not_to receive(:find_by)
      allow(ag_grp).to receive(:group).and_return(group)
      allow(ag_grp).to receive(:saved_change_to_group_id?).and_return(false)

      ag_grp.send(:clear_group_members_count_cache)
    end

    it 'skips cache clearing when group is nil' do
      group = create_group(@account)
      user = add_new_user(@account)
      ag_grp = AgentGroup.new(account_id: @account.id, group_id: group.id, user_id: user.id)

      allow(ag_grp).to receive(:group).and_return(nil)
      allow(ag_grp).to receive(:saved_change_to_group_id?).and_return(false)

      expect { ag_grp.send(:clear_group_members_count_cache) }.not_to raise_error
    end

    it 'skips old group cache lookup when old_group_id is nil' do
      group = create_group(@account)
      user = add_new_user(@account)
      ag_grp = AgentGroup.new(account_id: @account.id, group_id: group.id, user_id: user.id)

      allow(ag_grp).to receive(:group).and_return(group)
      allow(ag_grp).to receive(:saved_change_to_group_id?).and_return(true)
      allow(ag_grp).to receive(:saved_change_to_group_id).and_return([nil, group.id])
      expect(group).to receive(:clear_members_count_cache)
      expect(Group).not_to receive(:find_by)

      ag_grp.send(:clear_group_members_count_cache)
    end

    it 'skips old group cache clearing when old group no longer exists' do
      group = create_group(@account)
      user = add_new_user(@account)
      ag_grp = AgentGroup.new(account_id: @account.id, group_id: group.id, user_id: user.id)

      allow(ag_grp).to receive(:group).and_return(group)
      allow(ag_grp).to receive(:saved_change_to_group_id?).and_return(true)
      allow(ag_grp).to receive(:saved_change_to_group_id).and_return([999, group.id])
      allow(ag_grp).to receive(:account_id).and_return(@account.id)
      allow(Group).to receive(:find_by).with(id: 999, account_id: @account.id).and_return(nil)
      expect(group).to receive(:clear_members_count_cache)

      ag_grp.send(:clear_group_members_count_cache)
    end
  end

  describe '#clear_agent_member_observer_group_ids_cache' do
    context 'when agent is associated to a group' do
      it 'clears the cache' do
        group = create_group(@account)
        user = @account.agents.last.user
        ag_grp = AgentGroup.create(account_id: @account.id, group_id: group.id, user_id: user.id)
        expect(ag_grp).to receive(:clear_agent_member_observer_group_ids_cache).with(no_args)
        ag_grp.save!
      end
    end

    context 'when agent group is updated' do
      it 'clears the cache' do
        group = create_group(@account)
        user = @account.agents.last.user
        ag_grp = AgentGroup.create(account_id: @account.id, group_id: group.id, user_id: user.id)
        expect(ag_grp).to receive(:clear_agent_member_observer_group_ids_cache).with(no_args)
        ag_grp.update(observer: 1)
      end
    end

    context 'when agent group is destroyed' do
      it 'clears the cache' do
        @agent.make_current
        group = create_group(@account)
        user = @account.agents.last.user
        ag_grp = AgentGroup.create(account_id: @account.id, group_id: group.id, user_id: user.id)
        expect(ag_grp).to receive(:clear_agent_member_observer_group_ids_cache).with(no_args)
        ag_grp.destroy
      end
    end
  end

  describe '#clear_cache_and_update_group' do
    context 'when advanced access control is enabled and user has roles only for this group' do
      before do
        @agent.make_current
        allow(@account).to receive(:advanced_access_control_enabled?).and_return(true)
      end

      it 'updates user roles with assigned_items scope and nil group_id' do
        group = create_group(@account)
        workspace = @account.workspaces.first
        user = add_agent(@account, { user_roles_attributes: [role_id: @account.roles.agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: group.id, workspace_id: workspace.display_id] })
        user.user_roles.last.destroy
        ag_grp = AgentGroup.create(account_id: @account.id, group_id: group.id, user_id: user.id, workspace_id: workspace.display_id)
        expect_any_instance_of(RoleAssignmentService::Update).to receive(:call).and_call_original
        ag_grp.destroy
        user_role = user.user_roles.first
        expect(user_role.scope).to eq(User::SCOPE_MAPPING_BY_TOKEN['assigned_items'])
        expect(user_role.group_id).to eq(nil)
      end
    end
  end

  # Repro: user.save from AgentGroup#clear_cache_and_update_group re-entered destroy_user_cabs
  # mid-destroy_all. Fix: RequestStore tracks in-flight user ids (same pattern as channel_api etc.).
  #
  # Note: AgentGroup#restricted_attributes_destroy skips notify when destroyed_by_association is
  # true (Rails often sets this when destroying via user.agent_groups). That prevents BOTH real
  # emails and naive specs from seeing UserNotifier calls. We stub it false here so membership
  # notify runs and we can count duplicate notify_group_membership_changes per group_id.
  describe 'restricted group membership emails on agent deactivation (repro)', :aggregate_failures do
    before do
      @account.make_current
      Workspace.primary_workspace.make_current if Workspace.current.blank?
      @account.features.secret_groups.create unless @account.features_included?(:secret_groups)
      @account.reload
      @account.remove_instance_variable(:@secret_groups) if @account.instance_variable_defined?(:@secret_groups)
      @agent.make_current

      allow_any_instance_of(AgentGroup).to receive(:destroyed_by_association).and_return(false)
      allow(@account).to receive(:spam_email?).and_return(false)
      allow(@account).to receive(:secret_groups_enabled?).and_return(true)
      # create_group_with_agents only sets leader: true when this is true (see group_helper.rb).
      allow(@account).to receive(:features_included?).and_wrap_original do |m, *args|
        (args.size == 1 && args.first.to_sym == :secret_groups) ? true : m.call(*args)
      end
    end

    def repro_find_leader_role
      @account.roles.account_admin_role ||
        @account.roles.find_by(name: 'Admin') ||
        @account.roles.find_by(name: 'Account Admin')
    end

    def repro_create_agents(leader_role_id, member_role_id)
      leader = add_test_agent(@account, { role: leader_role_id })
      member = add_agent(@account, { role: member_role_id, member_of: [] })
      # Scope-only roles: clear entire-helpdesk rows so only per-group roles remain (AAC path).
      member.user_roles.where(group_id: nil).find_each(&:destroy)
      [leader, member]
    end

    def repro_create_restricted_groups(leader, member, workspace_id)
      Array.new(3) do |i|
        create_group_with_agents(@account, {
          name: "restricted-repro-#{(Time.now.to_f * 1000).to_i}-#{i}-#{SecureRandom.hex(4)}",
          restricted: true,
          agent_list: [leader.id, member.id],
          leader_list: [leader.id],
          workspace_id: workspace_id
        })
      end
    end

    def repro_assign_group_roles(member, groups, member_role_id, workspace_id)
      groups.each do |g|
        RoleAssignmentService::Create.new(
          role_hash: {
            user_id: member.id,
            role_id: member_role_id,
            workspace_id: workspace_id,
            scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'],
            group_id: g.id
          },
          user_obj: member
        ).call
      end
    end

    def repro_setup_group_scoped_role(member_role_id)
      workspace_id = @account.workspaces.first.display_id
      leader_role = repro_find_leader_role
      skip 'fixture account missing an account admin role' if leader_role.blank?

      leader, member = repro_create_agents(leader_role.id, member_role_id)
      groups = repro_create_restricted_groups(leader, member, workspace_id)
      repro_assign_group_roles(member, groups, member_role_id, workspace_id)
      member.reload
      expect(member.agent_groups.count).to eq(3), 'member must belong to 3 restricted groups'
      { member: member, groups: groups }
    end

    def member_role_for_repro
      @account.roles.find_by(name: 'IT Supervisor') ||
        @account.roles.agent_role ||
        @account.roles.account_admin_role
    end

    def count_membership_notifies_while
      notifies = []
      tp = TracePoint.new(:call) do |t|
        next unless t.self.is_a?(AgentGroup)
        next unless t.method_id == :notify_group_membership_changes

        notifies << t.self.group_id
      end
      tp.enable { yield }
      notifies
    end

    it 'with AAC + per-group role: one notify_group_membership_changes per restricted group (no re-entrant destroy_user_cabs)' do
      role = member_role_for_repro
      skip 'no usable role for per-group assignment' if role.blank?

      allow(@account).to receive(:advanced_access_control_enabled?).and_return(true)
      setup = repro_setup_group_scoped_role(role.id)

      notifies = count_membership_notifies_while { setup[:member].update!(deleted: true) }

      expect(notifies.size).to eq(3), "expected 3 notifies, got #{notifies.size}: #{notifies}"
      duplicate_groups = notifies.tally.select { |_, n| n > 1 }
      expect(duplicate_groups).to eq({}),
                                   "duplicate notify for same group_id: #{duplicate_groups.inspect}, sequence=#{notifies}"
    end

    it 'without AAC: still one notify per restricted group (no role teardown save during AG destroy)' do
      role = member_role_for_repro
      skip 'no usable role for per-group assignment' if role.blank?

      allow(@account).to receive(:advanced_access_control_enabled?).and_return(false)
      setup = repro_setup_group_scoped_role(role.id)

      notifies = count_membership_notifies_while { setup[:member].update!(deleted: true) }

      expect(notifies.size).to eq(3)
      expect(notifies.tally.values).to all(eq(1))
    end
  end
end
