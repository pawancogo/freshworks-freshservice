# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::Announcement::Email::SendToAudience do
  include Itil::AnnouncementHelper

  describe '#call' do
    context 'when MSP is enabled' do
      it 'calls send msp emails' do
        allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
        announcement = generate_announcements(1, 1)
        announcement.send_email = true
        announcement.save
        expect(Itil::Announcement::Email::SendMspEmails).to receive(:new).with(announcement: announcement, users: announcement.requesters_in_audience).and_return(double('SendMspEmails', call: nil)).at_least(:once)
        Itil::Announcement::Email::SendToAudience.new(announcement: announcement).call
      end
    end

    context 'when account has multiple_portals feature' do
      let(:announcement) { generate_announcements(1, 1, { workspace_id: Client::MSP_CLIENT_DISPLAY_ID }) }
      before do
        @account.features.multiple_portals.create
        announcement.send_email = true
        announcement.save
      end

      after do
        @account.features.multiple_portals.destroy
      end

      it 'calls SendGenericEmails' do
        expect(Itil::Announcement::Email::SendGenericEmails).to receive(:new).with(announcement: announcement, users: announcement.agents_in_audience).and_return(double('SendGenericEmails', call: nil))
        expect(described_class.new(announcement: announcement).call)
      end

      it 'calls SendMultiplePortalEmails' do
        expect(Itil::Announcement::Email::SendMultiplePortalEmails).to receive(:new).with(announcement: announcement, users: announcement.requesters_in_audience).and_return(double('SendMultiplePortalEmails', call: nil))
        expect(described_class.new(announcement: announcement).call)
      end
    end

    context 'when MSP is not enabled' do
      it 'doesn\'t call send msp emails' do
        allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(false)
        announcement = generate_announcements(1, 1)
        announcement.send_email = true
        announcement.cc_list = 'test@test.com, test1@test1.com'
        announcement.save
        expect(Itil::Announcement::Email::SendMspEmails).to_not receive(:new)
        Itil::Announcement::Email::SendToAudience.new(announcement: announcement).call
      end
    end
  end

  describe '#validate_email_all_audience' do
    let(:user1) { double('user1', email: 'user1@example.com') }
    let(:user2) { double('user2', email: 'user2@example.com') }
    context 'when All selected audience is enabled' do
      it 'Sends Email to both Audience and additional emails' do
        announcement = instance_double(Itil::Announcement, id: 1, visibility: 1, send_email: true, cc_list: 'test@test.com, test1@test1.com', audience: [user1, user2])
        allow(announcement).to receive(:email_all_audience?).and_return(true)
        expect_any_instance_of(Itil::Announcement::Email::SendToAudience).to receive(:send_generic_emails)
        Itil::Announcement::Email::SendToAudience.new(announcement: announcement).call
      end
    end

    context 'when All selected audience is disabled or nil' do
      it 'Sends Email only to additional emails and not audience' do
        announcement = instance_double(Itil::Announcement, id: 1, visibility: 1, send_email: true, cc_list: 'test@test.com, test1@test1.com')
        allow(announcement).to receive(:email_all_audience?).and_return(false)
        expect_any_instance_of(Itil::Announcement::Email::SendToAudience).to_not receive(:send_generic_emails)
        Itil::Announcement::Email::SendToAudience.new(announcement: announcement).call
      end
    end
  end
end
