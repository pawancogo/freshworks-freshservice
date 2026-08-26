# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Itil::MultiPortal::Email::Notifier do
  let(:account) { double('Account', id: 1) }
  let(:portal) { double('Portal', account: account, name: 'Portal Name', full_url: 'www.portal.com') }
  let(:email_notification) { double('EmailNotification') }
  let(:primary_email_config) { double('EmailConfig', to_email: 'tomail@example.com') }
  let(:workspace) { double('Workspace', email_notifications: email_notification, primary_email_config: primary_email_config) }
  let(:agents) { [double(Agent, email: "agent@example.com", helpdesk_agent: true, active: true)] }
  let(:contacts) { [instance_double(User, email: "contact@example.com", active: true)] }
  let(:users) { double('User', contacts: contacts, where: agents, active: true) }
  let(:notification_type) { 'PORTAL_ACCESS_MODIFIED' }

  subject do
    described_class.new(
      portal: portal,
      workspace: workspace,
      users: users,
      notification_type: notification_type
    )
  end

  before do
    allow(email_notification).to receive(:get_requester_template).and_return(['Requester Subject {{service_desk_name}}', 'Requester Body {{service_desk_url}}'])
    allow(email_notification).to receive(:get_agent_template).and_return(['Agent Subject {{service_desk_name}}', 'Agent Body {{service_desk_url}}'])
  end

  describe '#call' do
    context 'When requester_notification is enabled' do
      it 'sends requester emails' do
        allow(email_notification).to receive(:requester_notification?).and_return(true)
        allow(email_notification).to receive(:agent_notification?).and_return(true)
        allow(email_notification).to receive(:find_by).with(notification_type: 'PORTAL_ACCESS_MODIFIED').and_return(email_notification)
        allow(workspace).to receive(:display_id).and_return(Client::MSP_CLIENT_DISPLAY_ID)
        allow(Itil::Notifier).to receive(:send_with_sidekiq)
        allow_any_instance_of(Itil::MultiPortal::Email::Notifier).to receive(:agent_changed_own_portal_mapping?).and_return(false)
        allow(User).to receive(:current).and_return(double('User', email: "agent@example.com", active: false))
        subject.call

        expect(Itil::Notifier).to have_received(:send_with_sidekiq).twice

        expect(Itil::Notifier).to have_received(:send_with_sidekiq).with(
          :portal_access_mail,
          account,
          hash_including(
            to_emails: a_string_including("agent@example.com"),
            subject: a_string_including("Portal Name"),
            body: a_string_including("www.portal.com")
          )
        )
      end
    end

    context 'When requester_notification is enabled' do
      it 'sends requester emails' do
        allow(email_notification).to receive(:requester_notification?).and_return(false)
        allow(email_notification).to receive(:agent_notification?).and_return(false)
        allow(email_notification).to receive(:find_by).with(notification_type: 'PORTAL_ACCESS_MODIFIED').and_return(email_notification)
        allow(workspace).to receive(:display_id).and_return(Client::MSP_CLIENT_DISPLAY_ID)
        allow(User).to receive_message_chain(:current, :email).and_return("agent@example.com")
        allow(Itil::Notifier).to receive(:send_with_sidekiq)
        allow(User).to receive(:current).and_return(double('User', email: "agent@example.com", active: true))
        subject.call

        expect(Itil::Notifier).to have_received(:send_with_sidekiq).once

        expect(Itil::Notifier).to have_received(:send_with_sidekiq).with(
          :portal_access_mail,
          account,
          hash_including(
            to_emails: a_string_including("agent@example.com"),
            subject: a_string_including("Portal Name"),
            body: a_string_including("www.portal.com")
          )
        )
      end
    end
    context 'Coverage for inactive users' do
      it 'does not send for inactive users' do
        allow(email_notification).to receive(:requester_notification?).and_return(false)
        allow(email_notification).to receive(:agent_notification?).and_return(false)
        allow(email_notification).to receive(:find_by).with(notification_type: 'PORTAL_ACCESS_MODIFIED').and_return(email_notification)
        allow(workspace).to receive(:display_id).and_return(Client::MSP_CLIENT_DISPLAY_ID)
        allow(User).to receive_message_chain(:current, :email).and_return("agent@example.com")
        allow(Itil::Notifier).to receive(:send_with_sidekiq)
        allow(User).to receive(:current).and_return(double('User', email: "agent@example.com", active: false))
        subject.call

        expect(Itil::Notifier).to_not have_received(:send_with_sidekiq)
      end
      it 'does not even iterate through active users' do
        allow(email_notification).to receive(:requester_notification?).and_return(false)
        allow(email_notification).to receive(:agent_notification?).and_return(false)
        allow(email_notification).to receive(:find_by).with(notification_type: 'PORTAL_ACCESS_MODIFIED').and_return(email_notification)
        allow(workspace).to receive(:display_id).and_return(Client::MSP_CLIENT_DISPLAY_ID)
        allow(User).to receive_message_chain(:current, :email).and_return("agent@example.com")
        allow(Itil::Notifier).to receive(:send_with_sidekiq)
        allow_any_instance_of(Itil::MultiPortal::Email::Notifier).to receive(:agent_changed_own_portal_mapping?).and_return(false)
        allow(User).to receive(:current).and_return(double('User', email: "agent@example.com", active: false))
        subject.call
        expect(Itil::Notifier).to_not have_received(:send_with_sidekiq)
      end
      it 'handles inactive check for requester notifications' do
        allow(email_notification).to receive(:requester_notification?).and_return(true)
        allow(email_notification).to receive(:agent_notification?).and_return(false)
        allow(email_notification).to receive(:find_by).with(notification_type: 'PORTAL_ACCESS_MODIFIED').and_return(email_notification)
        allow(workspace).to receive(:display_id).and_return(Client::MSP_CLIENT_DISPLAY_ID)
        allow(Itil::Notifier).to receive(:send_with_sidekiq)
        allow_any_instance_of(Itil::MultiPortal::Email::Notifier).to receive(:agent_changed_own_portal_mapping?).and_return(false)
        allow(User).to receive(:current).and_return(double('User', email: "agent@example.com", active: false))
        allow(users).to receive(:contacts).and_return(
          [instance_double(User, email: "contact@example.com", active: false)]
        )
        allow_any_instance_of(Itil::MultiPortal::Email::Notifier).to receive(:agent_changed_own_portal_mapping?).and_return(false)
        subject.call
        expect(Itil::Notifier).to_not have_received(:send_with_sidekiq)
      end
      it 'Coverage for the notifier mail' do
        notifier = Itil::Notifier.new
        params = { to_emails: contacts[0].email, from_email: primary_email_config.to_email, body: "body", subject: "subject"}
        result = notifier.send(:portal_access_mail, account, params)
        expect(result.to).to contain_exactly('contact@example.com')
      end
    end
  end
end
