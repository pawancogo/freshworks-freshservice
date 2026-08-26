# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::Announcement::Email::Sender do
  include Itil::AnnouncementHelper

  describe '#call' do
    let(:announcement) { generate_announcements(1, 1) }
    before do
      announcement.send_email = true
      announcement.save
    end
    let(:emails) { Array.new(1) { Faker::Internet.email } }
    let(:portal_url) { Faker::Internet.url }

    context 'when recipient_emails are present' do
      it 'calls Itil::Notifier' do
        expect(Itil::Notifier).to receive(:send_with_sidekiq).with(:announcement_activation_mail, announcement, { recipients: emails, portal_url: nil })
        Itil::Announcement::Email::Sender.call(announcement: announcement, recipient_emails: emails)
      end
    end

    context 'when recipient_emails are present along with portal url' do
      it 'calls Itil::Notifier with portal URL' do
        expect(Itil::Notifier).to receive(:send_with_sidekiq).with(:announcement_activation_mail, announcement, { recipients: emails, portal_url: portal_url })
        Itil::Announcement::Email::Sender.call(announcement: announcement, recipient_emails: emails, portal_url: portal_url)
      end
    end

    context 'when recipient_emails are not present' do
      it 'does not call Itil::Notifier' do
        expect(Itil::Notifier).to_not receive(:send_with_sidekiq)
        Itil::Announcement::Email::Sender.call(announcement: announcement, recipient_emails: [])
      end
    end
  end
end
