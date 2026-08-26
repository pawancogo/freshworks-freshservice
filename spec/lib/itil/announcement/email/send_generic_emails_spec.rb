# frozen_string_literal: true

RSpec.describe Itil::Announcement::Email::SendGenericEmails do
  include Itil::AnnouncementHelper

  let(:user1) { double("user1", email: "user1@example.com") }
  let(:user2) { double("user2", email: "user2@example.com") }
  let(:users) { [user1, user2] }
  let(:batch_size) { 30 }
  let(:announcement) do
    announcement = generate_announcements(1, 1)
    announcement.send_email = true
    announcement
  end

  it "sends emails to users in batches" do
    expect(user1).to receive(:email).and_return("user1@example.com")
    expect(user2).to receive(:email).and_return("user2@example.com")
    expect(Itil::Announcement::Email::Sender).to receive(:call).with(announcement: announcement, recipient_emails: ["user1@example.com", "user2@example.com"])

    send_emails = described_class.new(announcement: announcement, users: users)
    send_emails.call
  end

  before do
    allow(users).to receive(:find_in_batches).and_yield(users)
  end
end
