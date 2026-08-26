# frozen_string_literal: true

RSpec.describe Itil::Announcement::Email::SendMspEmails, type: :service do
  include Itil::AnnouncementHelper
  include WorkspaceHelper

  let(:user1) { double('user', email: 'user1@example.com', helpdesk_agent: false, department_id: 1) }
  let(:user2) { double('user', email: 'user2@example.com', helpdesk_agent: false, department_id: 1) }
  let(:user3) { double('user', email: 'user3@example.com', helpdesk_agent: false, department_id: 2) }
  let(:department) { double('department', id: 1, portal_url: 'https://example.com') }
  let(:users) { [user1, user2, user3] }
  let(:portal_users) { [user1, user2] }
  let(:announcement) do
    announcement = generate_announcements(1, 1)
    announcement.send_email = true
    announcement
  end

  def create_itil_department(params = {})
    test_department = FactoryBot.build(:itil_department, account_id: params[:account_id] || @account.id)
    test_department.name = params[:name] || Faker::Lorem.characters(number: 30)
    test_department.domain_names = params[:domain_names] || ''
    test_department.save
    test_department.reload
  end

  before do
    allow(Account).to receive(:current).and_return(@account)
  end

  subject { described_class.new(announcement: announcement, users: users) }

  describe '#call' do
    it 'sends emails to portal users and non-portal users' do
      expect(subject).to receive(:send_emails_to_portal_users).and_call_original
      expect(subject).to receive(:send_emails_to_non_portal_users).and_call_original
      subject.call
    end

    context 'when there are no users' do
      let(:users) { [] }

      it 'does not send any emails' do
        expect(subject).not_to receive(:send_emails_to_portal_users)
        expect(subject).not_to receive(:send_emails_to_non_portal_users)
        subject.call
      end
    end
  end

  describe '#send_emails_to_portal_users' do
    before do
      allow(subject).to receive(:portals_with_departments).and_return({ department.id => department.portal_url })
    end

    it 'sends emails to users in each department portal' do
      allow(subject).to receive(:department_users).with(department.id).and_return(portal_users)
      allow(portal_users).to receive(:find_in_batches).with(batch_size: 50).and_yield(portal_users)
      allow(subject).to receive(:send_emails_to_non_portal_users).and_return(nil)
      expect(Itil::Announcement::Email::Sender).to receive(:call).with(announcement: announcement, recipient_emails: ['user1@example.com', 'user2@example.com'], portal_url: 'https://example.com')
      subject.call
    end

    it 'sends emails to user with their department portal url' do
      allow(users).to receive(:joins).with(:department_users).and_return(double('Users', where: portal_users))
      allow(portal_users).to receive(:find_in_batches).with(batch_size: 50).and_yield(portal_users)
      expect(Itil::Announcement::Email::Sender).to receive(:call).at_least(:once)
      subject.call
    end
  end
end
