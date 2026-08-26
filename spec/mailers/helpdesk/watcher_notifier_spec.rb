# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Helpdesk::WatcherNotifier, type: :mailer do
  include TicketHelper
  include NoteHelper

  let(:test_ticket) { create_ticket }
  let(:test_agent) do add_agent(@account, { name: Faker::Name.name,
    email: Faker::Internet.email,
    active: 1,
    role: SpecConstants::DEFAULT_USER_ROLE,
    agent: 1,
    ticket_permission: 1,
    role_ids: ["#{@account.roles.first.id}"] })
  end
  let(:subscription) { FactoryBot.build(:subscription, account_id: @account.id, ticket_id: test_ticket.id, user_id: test_agent.id) }

  let(:to_emails) { [Faker::Internet.email, Faker::Internet.email] }

  let(:test_note) { create_note({ source: test_ticket.source, ticket_id: test_ticket.id, body: Faker::Name.name, user_id: test_agent.id, to_emails: to_emails, from_email: Faker::Internet.email, cc_emails: [Faker::Internet.email], bcc_emails: [Faker::Internet.email] }) }

  let(:notify_on_status_change) { described_class.notify_on_status_change(test_ticket, subscription, ::Ticket::TicketField::TicketStatus::CLOSED, Faker::Name.name  ) }

  let(:notify_watcher_on_removal) { described_class.notify_watcher_on_removal(test_ticket, subscription.user) }

  let(:notify_on_reply) { described_class.notify_on_reply(test_ticket, subscription, test_note) }

  it 'render notify_on_status_change - email template' do
    expect(notify_on_status_change.subject).to eq("New Activity #{test_ticket.encode_display_id} #{test_ticket.subject} ")
    expect(notify_on_status_change.to.first).to eq(subscription.user.email)
  end

  it 'render notify_watcher_on_removal - email template' do
    expect(notify_watcher_on_removal.to).to eq([subscription.user.email])
  end

  it 'notify MSP', account_mode: :msp do
    notify_new_watcher = described_class.notify_new_watcher(test_ticket, subscription, test_ticket.agent_name)
    expect(notify_new_watcher.subject).to eq("Added as watcher of #{test_ticket.encode_display_id} #{test_ticket.subject}")
    expect(notify_new_watcher.to.first).to eq(subscription.user.email)
  end

  describe 'notify_new_watcher portal resolution' do
    let(:resolved_portal) { double('Portal', host: 'watcher-portal.example.com', url_protocol: 'https') }

    it 'uses resolved portal host and protocol when PortalResolver returns a portal' do
      allow(Email::PortalResolver).to receive(:resolve)
        .with(resolution_type: :workspace, workspace: test_ticket.workspace)
        .and_return(resolved_portal)

      mail = described_class.notify_new_watcher(test_ticket, subscription, test_ticket.agent_name)
      expect(mail.subject).to be_present
      expect(mail.to.first).to eq(subscription.user.email)
      expect(mail.body.encoded).to include('watcher-portal.example.com')
    end

    it 'falls back to account host and ticket url_protocol when PortalResolver returns nil' do
      allow(Email::PortalResolver).to receive(:resolve)
        .with(resolution_type: :workspace, workspace: test_ticket.workspace)
        .and_return(nil)

      mail = described_class.notify_new_watcher(test_ticket, subscription, test_ticket.agent_name)
      expect(mail.subject).to be_present
      expect(mail.to.first).to eq(subscription.user.email)
      expect(mail.body.encoded).not_to include('watcher-portal.example.com')
    end
  end

  it 'test if email type text set properly' do
    expect(notify_watcher_on_removal.header['X-FD-Type'].value).to eq('removed_as_watcher')
  end

  it 'render notify_on_reply - email template' do
    expect(notify_on_reply.subject).to eq("New Activity #{test_ticket.encode_display_id} #{test_ticket.subject} ")
    expect(notify_on_reply.to).to eq([subscription.user.email])
  end

  it 'render notify_on_status_change - email template' do
    expect(notify_on_status_change.subject).to eq("New Activity #{test_ticket.encode_display_id} #{test_ticket.subject} ")
    expect(notify_on_status_change.to.first).to eq(subscription.user.email)
    expect(notify_on_status_change.from.first).to eq(Mail::Address.new(test_ticket.friendly_reply_email).address)
  end
end
