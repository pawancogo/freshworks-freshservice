# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Cache::Memcache::Group, type: :helper do
  include GroupHelper
  include UsersHelper

  let(:account) { Account.current }
  let(:primary_workspace) { Workspace.primary_workspace }

  describe '#clear_cache' do
    context 'when clearing account groups cache' do
      it 'deletes account groups from memcache' do
        group = create_group(account, name: "TestGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id)
        cache_key = MemcacheKeys.key(:account_groups, group.account_id)

        allow(Workspace).to receive(:find_by).with(
          account_id: group.account_id,
          display_id: group.workspace_id
        ).and_return(nil)
        allow(group).to receive(:agent_group?).and_return(false)
        expect(MemcacheKeys).to receive(:delete_from_cache).with(cache_key)
        group.send(:clear_cache)
      end
    end

    context 'when workspace exists' do
      it 'clears workspace groups cache' do
        group = create_group(account, name: "TestGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id)
        workspace_cache_key = MemcacheKeys.multi_key(:workspace_groups, group.account_id, primary_workspace.display_id)
        account_groups_cache_key = MemcacheKeys.key(:account_groups, group.account_id)

        expect(MemcacheKeys).to receive(:delete_from_cache).with(account_groups_cache_key)
        expect(MemcacheKeys).to receive(:delete_from_cache).with(workspace_cache_key)
        expect(Account.current).to receive(:clear_restricted_group_ids_from_cache)
        group.send(:clear_cache)
      end
    end

    context 'when workspace does not exist' do
      it 'does not raise error when workspace is not found' do
        group = create_group(account, name: "TestGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id)

        # Mock Workspace.find_by to return nil
        allow(Workspace).to receive(:find_by).with(
          account_id: group.account_id,
          display_id: group.workspace_id
        ).and_return(nil)

        expect { group.send(:clear_cache) }.not_to raise_error
      end
    end

    context 'when group has workspace_id nil' do
      it 'handles nil workspace_id gracefully' do
        group = create_group(account, name: "TestGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id)
        group.update_column(:workspace_id, nil)

        expect { group.send(:clear_cache) }.not_to raise_error
      end
    end

    context 'restricted group cache clearing' do
      it 'calls clear_restricted_group_ids_cache_if_needed' do
        group = create_group(account, name: "RestrictedGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)

        expect(group).to receive(:clear_restricted_group_ids_cache_if_needed)
        group.send(:clear_cache)
      end
    end
  end

  describe '#clear_restricted_group_ids_cache_if_needed' do
    context 'when group is not an agent group' do
      it 'returns early without clearing cache' do
        group = create_group(account, name: "RestrictedGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)
        allow(group).to receive(:agent_group?).and_return(false)

        # Agent groups have type: 'Group', requester groups have type: 'RequesterGroup'
        expect(group).to receive(:agent_group?).and_return(false)
        expect(Account.current).not_to receive(:clear_restricted_group_ids_from_cache)

        group.send(:clear_restricted_group_ids_cache_if_needed)
      end
    end

    context 'when group is an agent group' do
      context 'when group is not destroyed and has no relevant changes' do
        it 'returns early without clearing cache' do
          group = create_group(account, name: "AgentGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: false)

          # Simulate no relevant changes
          allow(group).to receive(:destroyed?).and_return(false)
          allow(group).to receive(:previous_changes).and_return({})

          expect(Account.current).not_to receive(:clear_restricted_group_ids_from_cache)
          group.send(:clear_restricted_group_ids_cache_if_needed)
        end

        it 'returns early when only non-relevant attributes changed' do
          group = create_group(account, name: "AgentGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: false)
          group.update(name: "UpdatedName_#{Time.now.to_i}")

          # Only name changed, not restricted or id
          expect(group.previous_changes.keys).not_to include(:restricted, :id)
          expect(Account.current).not_to receive(:clear_restricted_group_ids_from_cache)

          group.send(:clear_restricted_group_ids_cache_if_needed)
        end
      end

      context 'when group is destroyed' do
        it 'clears restricted group ids cache' do
          group = create_group(account, name: "RestrictedGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)

          expect(Account.current).to receive(:clear_restricted_group_ids_from_cache)

          # Simulate after_commit callback during destroy
          allow(group).to receive(:destroyed?).and_return(true)
          group.send(:clear_restricted_group_ids_cache_if_needed)
        end

        it 'clears cache even if group was not restricted' do
          group = create_group(account, name: "UnrestrictedGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: false)

          expect(Account.current).to receive(:clear_restricted_group_ids_from_cache)

          # Simulate after_commit callback during destroy
          allow(group).to receive(:destroyed?).and_return(true)
          group.send(:clear_restricted_group_ids_cache_if_needed)
        end
      end

      context 'when restricted attribute changes' do
        it 'clears cache when group becomes restricted' do
          group = create_group(account, name: "AgentGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: false)

          expect(Account.current).to receive(:clear_restricted_group_ids_from_cache)

          # Simulate restricted changing from false to true
          group.restricted = true
          group.save
        end

        it 'clears cache when group becomes unrestricted' do
          group = create_group(account, name: "RestrictedGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)

          expect(Account.current).to receive(:clear_restricted_group_ids_from_cache)

          # Simulate restricted changing from true to false
          group.restricted = false
          group.save
        end
      end

      context 'when id changes (new record)' do
        it 'clears cache on create' do
          group = Group.new(
            account_id: account.id,
            name: "NewGroup_#{Time.now.to_i}",
            workspace_id: primary_workspace.display_id,
            restricted: true,
            type: 'Group'
          )

          # During create, id changes from nil to actual id
          expect(Account.current).to receive(:clear_restricted_group_ids_from_cache)

          group.save
        end
      end

      context 'when Account.current is nil' do
        it 'handles nil Account.current gracefully' do
          group = create_group(account, name: "RestrictedGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)

          allow(Account).to receive(:current).and_return(nil)
          allow(group).to receive(:destroyed?).and_return(true)

          expect { group.send(:clear_restricted_group_ids_cache_if_needed) }.not_to raise_error
        end
      end
    end

    context 'integration test with actual lifecycle' do
      it 'clears cache when group is updated with restricted as true' do
        # Create
        group = create_group(account, name: "LifecycleGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: false)

        # Update to restricted
        expect(Account.current).to receive(:clear_restricted_group_ids_from_cache).at_least(:once)
        group.update(restricted: true)
        expect(group.restricted).to be true
      end

      it 'clears cache when group is updated with restricted as false' do
        # Create
        group = create_group(account, name: "LifecycleGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)

        # Update back to unrestricted
        expect(Account.current).to receive(:clear_restricted_group_ids_from_cache).at_least(:once)
        group.update(restricted: false)
        expect(group.restricted).to be false
      end

      it 'clears cache when group is destroyed' do
        # Create
        group = create_group(account, name: "LifecycleGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)

        # Destroy
        expect(group).to receive(:update_shared_dashboards)
        expect(Account.current).to receive(:clear_restricted_group_ids_from_cache).at_least(:once)
        group.destroy
      end
    end

    context 'edge cases' do
      it 'handles multiple simultaneous changes including restricted' do
        group = create_group(account, name: "MultiChangeGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: false)

        expect(Account.current).to receive(:clear_restricted_group_ids_from_cache).at_least(:once)

        # Update multiple attributes including restricted
        group.update(
          name: "NewName_#{Time.now.to_i}",
          description: "New description",
          restricted: true
        )
      end

      it 'only clears restricted cache once per transaction' do
        group = create_group(account, name: "SingleClearGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: false)

        # Should only be called once even though after_commit runs
        expect(Account.current).to receive(:clear_restricted_group_ids_from_cache).once

        group.update(restricted: true)
      end

      it 'does not clear restricted cache when restricted attribute does not actually change' do
        group = create_group(account, name: "NoChangeGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id, restricted: true)

        # Clear previous changes
        group.reload

        # Update with same restricted value
        expect(Account.current).not_to receive(:clear_restricted_group_ids_from_cache)

        # This should not trigger restricted cache clear since value doesn't change
        group.update(name: "JustNameChange_#{Time.now.to_i}")
      end
    end
  end

  describe 'workspace association handling' do
    context 'with missing workspace' do
      it 'gracefully handles missing workspace using safe navigation' do
        group = create_group(account, name: "OrphanGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id)

        # Simulate workspace being deleted
        allow(Workspace).to receive(:find_by).and_return(nil)

        # Should not raise error due to &. safe navigation
        expect { group.send(:clear_cache) }.not_to raise_error
      end
    end
  end

  describe '#members_count_from_cache' do
    it 'fetches and memoizes total agent group count including observers' do
      group = create_group(account, name: "MembersCountGroup_#{Time.now.to_i}", workspace_id: primary_workspace.display_id)
      member = add_new_user(account)
      observer = add_new_user(account)
      group.agent_groups.create!(account_id: account.id, user_id: member.id, group_id: group.id, observer: false, workspace_id: group.workspace_id)
      group.agent_groups.create!(account_id: account.id, user_id: observer.id, group_id: group.id, observer: true, workspace_id: group.workspace_id)

      cache_key = MemcacheKeys.multi_key(:agent_group_members_count, account.id, group.id)
      expect(MemcacheKeys).to receive(:fetch).with(cache_key).and_call_original

      expect(group.members_count_from_cache).to eq(2)
      expect(group.members_count_from_cache).to eq(2)
    end
  end
end
