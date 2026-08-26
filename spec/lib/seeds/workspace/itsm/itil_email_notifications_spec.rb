# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Seeds::Workspace::Itsm::ItilEmailNotifications, type: :model do

  context 'when current account is not a cloned account' do

    before do
      allow(Current).to receive(:workspace_creation_seeding).and_return({ workspace_id: Account.current.workspaces.primary_workspace.display_id })
    end

    it 'seeds EmailNotification' do
      expect(Itil::EmailNotification).to receive(:seed_many).exactly(3).times
      described_class.call
    end

    it 'seeds EmailNotification when cloned_instance_sync_completed is false' do
      allow_any_instance_of(Account).to receive(:cloned_instance_sync_completed?).and_return(false)
      expect(Itil::EmailNotification).to receive(:seed_many).exactly(2).times
      described_class.call
    end

  end
end
