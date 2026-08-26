# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Seeds::Workspace::Itsm::PurchaseOrderEmailNotifications, type: :model do

  context 'when current account is not a cloned account' do
    before do
      allow(Current).to receive(:workspace_creation_seeding).and_return({ workspace_id: Account.current.workspaces.primary_workspace.display_id })
    end
    it 'seeds purchaseOrderEmailNotifications' do
      expect( Itil::EmailNotification).to receive(:seed_many)
      described_class.call
    end

    it 'seeds purchaseOrderEmailNotifications when cloned_instance_sync_completed is false' do
      expect( Itil::EmailNotification).not_to receive(:seed_many)
      allow_any_instance_of(Account).to receive(:cloned_instance_sync_completed?).and_return(false)
      described_class.call
    end

  end
end
