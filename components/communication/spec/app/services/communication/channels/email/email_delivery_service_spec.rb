# frozen_string_literal: true

require_relative '../../../../../spec_helper'

RSpec.describe Communication::Channels::Email::EmailDeliveryService, 'type' => :serviceobject do
  include CommunicationHelper
  include CommunicationChannelHelper
  include GroupHelper
  include Itil::RequesterGroupHelper

  let(:account) do
    @account.make_current
  end

  let(:communication) do
    create_communication(account, sender_id: sender.user.id, sender_email: sender.user.email, object_id: account.tickets.last.display_id)
  end

  let(:communication_channel_with_agent) do
    create_communication_channel(account, communication, notifiers: agent_as_notifiers)
  end

  let(:communication_channel_with_requester) do
    create_communication_channel(account, communication, notifiers: requester_as_notifiers)
  end

  let(:communication_channel_with_agent_group) do
    create_communication_channel(account, communication, notifiers: grp_as_notifiers)
  end

  let(:communication_channel_with_requester_group) do
    create_communication_channel(account, communication, notifiers: req_grp_as_notifiers)
  end

  let(:communication_channel_with_email) do
    create_communication_channel(account, communication, notifiers: email_notifiers)
  end

  let(:sender) do
    add_agent_to_account(account, { 'first_name' => 'MIM', 'last_name' => 'Sender', 'email' => Faker::Internet.email, active: 1 })
  end

  let(:agent) do
    add_agent_to_account(account, { 'first_name' => 'MIM', 'last_name' => 'Agent', 'email' => Faker::Internet.email, active: 1 })
  end

  let(:requester) do
    add_new_user(account)
  end

  let(:group) do
    create_group_with_agents(account, { agent_list: [agent.user.id] })
  end

  let(:requester_group) do
    add_manual_requester_group(account, { requester_id: [requester.id] })
  end

  let(:agent_as_notifiers) do
    [{ 'id' => agent.user.id, 'type' => Communication::Constants::NOTIFIER_TYPES_BY_NAME['agent'], 'address' => agent.user.email }]
  end

  let(:requester_as_notifiers) do
    [{ 'id' => requester.id, 'type' => Communication::Constants::NOTIFIER_TYPES_BY_NAME['requester'], 'address' => requester.email }]
  end

  let(:grp_as_notifiers) do
    [{ 'id' => group.id, 'type' => Communication::Constants::NOTIFIER_TYPES_BY_NAME['agent_group'], 'address' => group.name }]
  end

  let(:req_grp_as_notifiers) do
    [{ 'id' => requester_group.id, 'type' => Communication::Constants::NOTIFIER_TYPES_BY_NAME['requester_group'], 'address' => requester_group.name }]
  end

  let(:email_notifiers) do
    [{ 'type' => Communication::Constants::NOTIFIER_TYPES_BY_NAME['email'], 'address' => Faker::Internet.email }]
  end

  let(:no_reply) do
    'no-reply@test_mim.com'
  end

  let(:test_tag) { Mail.random_tag }
  let(:fixed_time) { Time.now.utc }

  let(:headers) do
    {
      'Auto-Submitted': 'auto-generated',
      'Message-ID': "<#{test_tag}.#{::Socket.gethostname}@notification.freshgenie.com>",
      'Reply-to': communication.messagable.reply_email_config.random_noreply_email,
      'X-Auto-Response-Suppress': 'DR, RN, OOF, AutoReply',
      from: communication.messagable.reply_email_config.reply_email,
      sent_on: fixed_time,
      subject: communication.subject
    }
  end

  before do
    allow_any_instance_of(EmailConfig).to receive(:random_noreply_email).and_return(no_reply)
    allow_any_instance_of(Communication::CommunicationMessage).to receive(:s3_message_content).and_return(communication.message)
    allow(Mail).to receive(:random_tag).and_return(test_tag)
    allow(Time).to receive(:now).and_return(fixed_time)
  end

  context 'send communications' do
    it 'sends email to agents' do
      communication_channel_with_agent
      expect(Communication::EmailNotifier).to receive(:send_communication).with(
        communication, headers, [%("#{agent.user.name}" <#{agent.user.email}>)]).and_call_original
      described_class.new(communication).send_communications
    ensure
      communication_channel_with_agent.destroy
    end

    it 'sends email to requesters' do
      communication_channel_with_requester

      expect(Communication::EmailNotifier).to receive(:send_communication).with(
        communication, headers, [%("#{requester.name}" <#{requester.email}>)]).and_call_original
      described_class.new(communication).send_communications
    ensure
      communication_channel_with_requester.destroy
    end

    it 'sends email to all agents in agent group' do
      communication_channel_with_agent_group

      expect(Communication::EmailNotifier).to receive(:send_communication).with(
        communication, headers, [%("#{agent.user.name}" <#{agent.user.email}>)]).and_call_original
      described_class.new(communication).send_communications
    ensure
      communication_channel_with_agent_group.destroy
    end

    it 'sends email to all requesters in requester group' do
      communication_channel_with_requester_group

      expect(Communication::EmailNotifier).to receive(:send_communication).with(
        communication, headers, [%("#{requester.name}" <#{requester.email}>)]).and_call_original
      described_class.new(communication).send_communications
    ensure
      communication_channel_with_requester.destroy
    end

    it 'sends email to any given email' do
      communication_channel_with_email
      expect(Communication::EmailNotifier).to receive(:send_communication).with(
        communication, headers, [email_notifiers.first['address']]).and_call_original
      described_class.new(communication).send_communications
    ensure
      communication_channel_with_email.destroy
    end

    it 'sends batch email to any given emails' do
      batch_email_notifiers = [
        { 'type' => Communication::Constants::NOTIFIER_TYPES_BY_NAME['email'], 'address' => Faker::Internet.email },
        { 'type' => Communication::Constants::NOTIFIER_TYPES_BY_NAME['email'], 'address' => Faker::Internet.email },
        { 'type' => Communication::Constants::NOTIFIER_TYPES_BY_NAME['email'], 'address' => Faker::Internet.email },
        { 'type' => Communication::Constants::NOTIFIER_TYPES_BY_NAME['email'], 'address' => Faker::Internet.email }
      ]
      communication_channel_with_batch_emails = create_communication_channel(account, communication, notifiers: batch_email_notifiers)
      allow(EmailHelper).to receive(:batch_emails)
                              .with(batch_email_notifiers.map { |notifier| notifier['address'] })
                              .and_yield(batch_email_notifiers.map { |notifier| notifier['address'] })
      allow(EmailNotifier).to receive(:send_communication).and_return(double('Email', deliver_custom: true))
      expect(EmailHelper).to receive(:batch_emails)
                               .with(batch_email_notifiers.map { |notifier| notifier['address'] })
                               .and_yield(batch_email_notifiers.map { |notifier| notifier['address'] })
      expect(Communication::EmailNotifier).to receive(:send_communication).with(
        communication, headers, batch_email_notifiers.map { |notifier| notifier['address'] }).and_call_original
      described_class.new(communication).send_communications
    ensure
      communication_channel_with_batch_emails.destroy
    end

    it 'does not send emails when no emails are provided' do
      batch_email_notifiers = []
      communication_channel_with_batch_emails = create_communication_channel(account, communication, notifiers: batch_email_notifiers)
      allow(EmailHelper).to receive(:batch_emails)
                              .with(batch_email_notifiers)
                              .and_yield(batch_email_notifiers)
      allow(EmailNotifier).to receive(:send_communication).and_return(double('Email', deliver_custom: true))

      expect(EmailHelper).to receive(:batch_emails).with(batch_email_notifiers).and_yield(batch_email_notifiers)
      expect(EmailNotifier).not_to receive(:send_communication)
      described_class.new(communication).send_communications
    ensure
      communication_channel_with_batch_emails.destroy
    end
  end

  it 'sends batch emails to a large number of recipients' do
    large_batch_email_notifiers = Array.new(100) do
      { 'type' => Communication::Constants::NOTIFIER_TYPES_BY_NAME['email'], 'address' => Faker::Internet.email }
    end
    communication_channel_with_batch_emails = create_communication_channel(account, communication, notifiers: large_batch_email_notifiers)
    allow(EmailHelper).to receive(:batch_emails)
                            .with(large_batch_email_notifiers.map { |notifier| notifier['address'] })
                            .and_yield(large_batch_email_notifiers.map { |notifier| notifier['address'] })
    allow(EmailNotifier).to receive(:send_communication).and_return(double('Email', deliver_custom: true))
    expect(EmailHelper).to receive(:batch_emails).with(large_batch_email_notifiers.map { |notifier| notifier['address'] })
                        .and_yield(large_batch_email_notifiers.map { |notifier| notifier['address'] })
    expect(Communication::EmailNotifier).to receive(:send_communication).with(communication, headers,
                          large_batch_email_notifiers.map { |notifier| notifier['address'] }).and_call_original
    described_class.new(communication).send_communications
  ensure
    communication_channel_with_batch_emails.destroy
  end

  context 'send preview' do
    it 'sends preview', preview: true do
      communication_channel_with_agent
      expect(Communication::EmailNotifier).to receive(:send_preview).with(communication, headers, [communication.sender_email]).and_call_original
      described_class.new(communication).send_preview
    ensure
      communication_channel_with_agent.destroy
    end
  end
end
