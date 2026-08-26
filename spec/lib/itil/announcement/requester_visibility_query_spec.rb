# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::Announcement::RequesterVisibilityQuery do
  include Itil::AnnouncementHelper
  include Itil::RequesterGroupHelper
  include GroupHelper
  include AnnouncementTestHelper

  describe '#call' do
    context 'when user is requester' do
      it 'returns portal announcements visible to the requester' do
        @account.make_current
        @requester = add_new_user(@account, { active: true })
        @requester.make_current
        accessible_announcement = FactoryBot.create(:announcement, visibility: Itil::Announcement::VISIBILITY_BY_SYMBOL[:everyone])
        requesters_only_announcement = FactoryBot.create(:announcement, visibility: Itil::Announcement::VISIBILITY_BY_SYMBOL[:requesters_only])
        agents_only_announcement = FactoryBot.create(:announcement, visibility: Itil::Announcement::VISIBILITY_BY_SYMBOL[:agents_only])
        query = Itil::Announcement::RequesterVisibilityQuery.new(user: @requester)
        subject = query.call
        expect(subject).to include(accessible_announcement)
        expect(subject).to_not include(agents_only_announcement)
        expect(subject).to include(requesters_only_announcement)
      end
    end

    context 'when user part of requester group' do
      it 'shows announcements of requester group' do
        @account.make_current
        requester_group = create_requester_group(@account)
        @requester = add_new_user(@account, {requester_group_ids: requester_group.id})
        @requester.make_current
        announcement = create_announcement_with_group_visibility(requester_group_ids: [requester_group.id])
        query = Itil::Announcement::RequesterVisibilityQuery.new(user: @requester)
        subject = query.call
        expect(subject).to include(announcement)
      end
    end

    context 'when the account is msp', account_mode: :msp do
      let(:workspace) { @account.workspaces.find_by(display_id: Client::MSP_CLIENT_DISPLAY_ID) }

      context 'when user is not part of visible_to_workspace_ids' do
        it 'does not show announcements of visible_to_workspace_ids' do
          requester = add_new_user(@account, { active: true })
          announcement = announcement_with_active_default_client_workspace
          query = Itil::Announcement::RequesterVisibilityQuery.new(user: requester)
          subject = query.call
          expect(subject).not_to include(announcement)
        end
      end

      context 'when user part of visible_to_workspace_ids' do
        it 'shows announcements of visible_to_workspace_ids' do
          workspace.make_current
          requester = add_new_user(@account, { active: true })
          announcement = announcement_with_active_default_client_workspace
          Workspace.current.workspace_users.create(user_id: requester.id, workspace_id: announcement.workspace_id)
          query = Itil::Announcement::RequesterVisibilityQuery.new(user: requester)
          subject = query.call
          expect(subject).to include(announcement)
        end
      end
    end
  end
end
