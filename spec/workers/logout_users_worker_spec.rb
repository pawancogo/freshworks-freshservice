# frozen_string_literal: true
require 'rails_helper'

RSpec.describe LogoutUsersWorker, type: :worker do
  let(:worker) { described_class.new }
  # let(:account) { create(:account) }
  let(:workspace) { @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }
  let(:user) { create_dummy_customer }

  before do
    allow(Account).to receive(:current).and_return(@account)
    allow_any_instance_of(Workspace).to receive(:email_domains).and_return(['exampletest.com'])
  end

  describe '#perform' do
    context 'when event_type is email_domains_updated' do
      let(:args) { { event_type: 'email_domains_updated', workspace_id: workspace.id } }

      it 'logs out users with matching email domains' do
        user.update(email: 'user@example.com')
        allow_any_instance_of(Workspace).to receive(:associated_users).and_return(User.where(id: user.id))

        expect_any_instance_of(User).to receive(:reset_persistence_token!)
        worker.perform(args)
      end
    end

    context 'when event_type is portal_mapping_updated' do
      let(:args) { { event_type: 'portal_mapping_updated', workspace_ids: [workspace.id] } }

      it 'logs out users associated with the given workspace IDs' do
        workspace.workspace_users.create(user_id: user.id)
        allow(@account).to receive(:workspaces_from_cache_by_display_ids).and_return({ workspace.display_id => { id: workspace.id } })

        expect_any_instance_of(User).to receive(:reset_persistence_token!)
        worker.perform(args)
      end
    end

    context 'when event_type is client_deactivated' do
      let(:args) { { event_type: 'client_deactivated', workspace_id: workspace.id } }

      it 'logs out users associated with the deactivated client' do
        allow_any_instance_of(Workspace).to receive(:associated_users).and_return(User.where(id: user.id))

        expect_any_instance_of(User).to receive(:reset_persistence_token!)
        worker.perform(args)
      end
    end
  end

  describe '#fetch_users_for_email_domain_case' do
    let(:args) { { workspace_id: workspace.id } }

    it 'fetches users with matching email domains' do
      user.update(email: 'user@example.com')
      allow_any_instance_of(Workspace).to receive(:associated_users).and_return(User.where(id: user.id))

      result = worker.send(:fetch_users_for_email_domain_case, args)
      expect(result).to include(user)
    end
  end

  describe '#fetch_users_for_portal_mapping_case' do
    let(:args) { { workspace_ids: [workspace.id] } }

    it 'fetches users associated with the given workspace IDs' do
      workspace.workspace_users.create(user_id: user.id)
      allow(@account).to receive(:workspaces_from_cache_by_display_ids).and_return({ workspace.display_id => { id: workspace.id } })

      result = worker.send(:fetch_users_for_portal_mapping_case, args)
      expect(result).to include(user)
    end
  end

  describe '#fetch_users_for_client' do
    let(:args) { { workspace_id: workspace.id } }

    it 'fetches users associated with the given workspace' do
      allow_any_instance_of(Workspace).to receive(:associated_users).and_return(User.where(id: user.id))

      result = worker.send(:fetch_users_for_client, args)
      expect(result).to include(user)
    end
  end

  describe '#logout_user' do
    it 'resets the persistence token for the given user' do
      expect_any_instance_of(User).to receive(:reset_persistence_token!)
      worker.send(:logout_user, user)
    end
  end

  describe '#get_display_ids_from_workspace_ids' do
    let(:workspace_ids) { [workspace.id] }

    it 'returns display IDs for matching workspace IDs' do
      allow(@account).to receive(:workspaces_from_cache_by_display_ids).and_return({ workspace.display_id => { id: workspace.id } })

      result = worker.send(:get_display_ids_from_workspace_ids, workspace_ids)
      expect(result).to include(workspace.display_id)
    end

    it 'returns an empty array if no matching workspace IDs are found' do
      allow(@account).to receive(:workspaces_from_cache_by_display_ids).and_return({})

      result = worker.send(:get_display_ids_from_workspace_ids, workspace_ids)
      expect(result).to be_empty
    end
  end
  describe '#fetch_users' do
    context 'when event_type is email_domains_updated' do
      let(:args) { { event_type: 'email_domains_updated', workspace_id: workspace.id } }

      it 'fetches users with matching email domains' do
        user.update(email: 'user@example.com')
        allow_any_instance_of(Workspace).to receive(:associated_users).and_return(User.where(id: user.id))

        result = worker.send(:fetch_users, args)
        expect(result).to include(user)
      end
    end

    context 'when event_type is portal_mapping_updated' do
      let(:args) { { event_type: 'portal_mapping_updated', workspace_ids: [workspace.id] } }

      it 'fetches users associated with the given workspace IDs' do
        workspace.workspace_users.create(user_id: user.id)
        allow(@account).to receive(:workspaces_from_cache_by_display_ids).and_return({ workspace.display_id => { id: workspace.id } })

        result = worker.send(:fetch_users, args)
        expect(result).to include(user)
      end
    end

    context 'when event_type is client_deactivated' do
      let(:args) { { event_type: 'client_deactivated', workspace_id: workspace.id } }

      it 'fetches users associated with the deactivated client' do
        allow_any_instance_of(Workspace).to receive(:associated_users).and_return(User.where(id: user.id))

        result = worker.send(:fetch_users, args)
        expect(result).to include(user)
      end
    end

    context 'when event_type is unknown' do
      let(:args) { { event_type: 'unknown_event', workspace_id: workspace.id } }

      it 'returns nil' do
        result = worker.send(:fetch_users, args)
        expect(result).to be_nil
      end
    end

    context 'when workspace has no email domains' do
      it 'returns no users' do
        allow_any_instance_of(Workspace).to receive(:email_domains).and_return([])
        allow_any_instance_of(Workspace).to receive(:associated_users).and_return(User.where(id: user.id))

        result = worker.send(:fetch_users_for_email_domain_case, { workspace_id: workspace.id })
        expect(result).to be_empty
      end
    end
  end
end
