# frozen_string_literal: true

RSpec.describe Itil::Announcement::Email::SendMultiplePortalEmails do
  include Itil::AnnouncementHelper
  include ClientHelper

  context 'when the account mode is MSP', account_mode: :msp do
    let(:users_arr) { Array.new(3) { add_new_user(@account) } }
    let(:client1) { create_client }
    let(:client2) { create_client }
    let(:users) { @account.users.where(id: users_arr.map(&:id)) }
    let(:portal1) { Portal.create!({ name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" }) }
    let(:portal2) { Portal.create!({ name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" }) }
    let(:announcement) { generate_announcements(1, 1) }

    subject { described_class.new(announcement: announcement, users: users) }

    before do
      # Add users to workspaces
      client1.workspace_users.create(user_id: users_arr[0].id)
      client1.workspace_users.create(user_id: users_arr[1].id)
      client2.workspace_users.create(user_id: users_arr[2].id)

      # Stubs for portal creation
      allow_any_instance_of(Portal).to receive(:validate_cert_request_needed?).and_return(false)
    end

    describe '#call' do
      context 'when no portal is set' do
        it 'does not send any emails' do
          expect(Itil::Announcement::Email::Sender).not_to receive(:call)
          subject.call
        end
      end

      context 'when default portal is set' do
        let(:main_portal) { @account.main_portal_from_cache }

        before do
          # Associating portals with clients
          WorkspaceSharedSetting.create!({account: @account, workspace: client1, setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal], setting_id: main_portal.id, created_by: @account.users.last.email})
          WorkspaceSharedSetting.create!({account: @account, workspace: client2, setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal], setting_id: main_portal.id, created_by: @account.users.last.email})
        end

        it 'sends emails to client portal users' do
          expect(Itil::Announcement::Email::Sender).to receive(:call).with(announcement: announcement, recipient_emails: [users_arr[0].email, users_arr[1].email], portal_url: main_portal.full_url)
          expect(Itil::Announcement::Email::Sender).to receive(:call).with(announcement: announcement, recipient_emails: [users_arr[2].email], portal_url: main_portal.full_url)
          subject.call
        end
      end

      context 'when non default portal is set' do
        before do
          # Associating portals with clients
          WorkspaceSharedSetting.create!({account: @account, workspace: client1, setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal], setting_id: portal1.id, created_by: @account.users.last.email})
          WorkspaceSharedSetting.create!({account: @account, workspace: client2, setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal], setting_id: portal2.id, created_by: @account.users.last.email})
        end

        it 'sends emails to client portal users' do
          expect(Itil::Announcement::Email::Sender).to receive(:call).with(announcement: announcement, recipient_emails: [users_arr[0].email, users_arr[1].email], portal_url: client1.portal.full_url)
          expect(Itil::Announcement::Email::Sender).to receive(:call).with(announcement: announcement, recipient_emails: [users_arr[2].email], portal_url: client2.portal.full_url)
          subject.call
        end

        context 'when there are no users' do
          let(:users) { [] }

          it 'does not send any emails' do
            expect(Itil::Announcement::Email::Sender).not_to receive(:call)
            subject.call
          end
        end
      end
    end
  end
end
