# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::VirtualAgentTicketReply, type: :unit do
  include TicketHelper

  let(:channel_type)         { 'slack' }
  let(:channel_thread_id)    { '12345' }
  let(:message_text)         { 'Hello!' }
  let(:attachments_payload)  { [{ 'id' => 'file‑1', 'url' => 'https://filestore/f1.png' }] }

  let(:params) do
    {
      channel_type:      channel_type,
      channel_thread_id: channel_thread_id,
      message: {
        content: { text: message_text, markdown_text: message_text },
        attachments: []
      },
      client: { channel_unique_id: 'workspace‑1' }
    }
  end

  let(:ticket)      { create_ticket }
  let(:note_params) { { note_body_attributes: { body_html: message_text } } }

  let(:add_reply) do
    instance_double(ServiceBot::Services::TicketReply,
                    valid?:   true,
                    execute:  true)
  end

  before do
    non_auto_ticket_relation = double('non_auto_ticket_relation')
    allow(ServicebotThread).to receive(:non_auto_ticket).and_return(non_auto_ticket_relation)
    allow(non_auto_ticket_relation).to receive(:find_by)
      .with(thread_id: channel_thread_id)
      .and_return(instance_double(ServicebotThread, threadable: ticket))

    allow(ServiceBot::Services::TicketReply).to receive(:new).and_return(add_reply)
  end

  subject(:service) { described_class.new(params: params) }

  describe '#call' do
    context 'when reply text is present' do
      it 'saves the ticket reply' do
        expect(service).to receive(:save_ticket_reply)
        service.call
      end
    end

    context 'when reply text is blank' do
      let(:params) { super().deep_merge(message: { content: { text: '' } }) }

      it 'does nothing' do
        expect(service).not_to receive(:save_ticket_reply)
        service.call
      end
    end
  end

  describe '#save_ticket_reply' do
    it 'executes add_reply when it is valid' do
      expect(service).to receive(:add_reply).twice.and_return(add_reply)
      service.send(:save_ticket_reply)
    end

    it 'skips execute when add_reply is invalid' do
      allow(add_reply).to receive(:valid?).and_return(false)

      expect(service).to receive(:add_reply).once.and_return(add_reply)
      expect(add_reply).not_to receive(:execute)

      service.send(:save_ticket_reply)
    end
  end

  describe '#add_reply' do
    let(:saved_attachments) { attachments_payload }

    before do
      allow(service).to receive(:saved_attachments).and_return(saved_attachments)
    end

    it 'passes note_params, ticket, channel_type and attachments' do
      expect(ServiceBot::Services::TicketReply).to receive(:new).with(
        params:       note_params,
        ticket:       ticket,
        channel_type: channel_type,
        attachments:  saved_attachments
      ).and_return(add_reply)

      expect(service.send(:add_reply)).to eq(add_reply)
    end
  end

  describe '#reply_text' do
    context 'when multi‑modal support is OFF' do
      before { allow(Account).to receive_message_chain(:current, :mee_multi_modal_support?).and_return(false) }

      it 'returns plain text' do
        expect(service.send(:reply_text)).to eq(message_text)
      end
    end

    context 'when multi‑modal support is ON and attachments exist' do
      let(:params) do
        super().deep_merge(
          message: {
            content:     { text: message_text, markdown_text: 'markdown!' },
            attachments: attachments_payload
          }
        )
      end

      before do
        allow(Account).to receive_message_chain(:current, :mee_multi_modal_support?).and_return(true)

        builder = instance_double(ServiceBot::Utils::ConversationEntryBuilder, cleaned_message: '<cleaned>')
        allow(ServiceBot::Utils::ConversationEntryBuilder).to receive(:new).and_return(builder)

        allow(service).to receive(:saved_attachments).and_return(attachments_payload)
      end

      it 'returns cleaned_message from ConversationEntryBuilder' do
        expect(service.send(:reply_text)).to eq('<cleaned>')
      end
    end
  end

  describe '#saved_attachments' do
    context 'when multi-modal support is enabled' do
      let(:attachments) { [{ 'id' => '123' }] }

      let(:params) do
        super().merge(
          message: { attachments: attachments },
          client: { channel_unique_id: 'abc-workspace' }
        )
      end

      before do
        allow(Account).to receive_message_chain(:current, :mee_multi_modal_support?).and_return(true)
        repo_instance = instance_double(ServiceBot::Utils::AttachmentRepository, saved_attachments: ['file1'])
        allow(ServiceBot::Utils::AttachmentRepository).to receive(:new).with(params: {
          channel_type:      'slack',
          channel_unique_id: 'abc-workspace',
          attachments:       attachments
        }).and_return(repo_instance)
      end

      it 'returns saved attachments from repository' do
        expect(service.send(:saved_attachments)).to eq(['file1'])
      end
    end

    context 'when multi-modal support is disabled' do
      before { allow(Account).to receive_message_chain(:current, :mee_multi_modal_support?).and_return(false) }

      it 'returns empty array' do
        expect(service.send(:saved_attachments)).to eq({})
      end
    end
  end

  describe '#context' do
    let(:attachments) { [{ 'id' => '456' }] }

    let(:params) do
      super().merge(
        message: { attachments: attachments },
        client: { channel_unique_id: 'abc-workspace' }
      )
    end

    it 'builds expected context hash' do
      expect(service.send(:context)).to eq(
        {
          channel_type:      'slack',
          channel_unique_id: 'abc-workspace',
          attachments:       attachments
        }
      )
    end
  end

  describe '#gchat_channel? (private)' do
    context 'when channel_type is GCHAT' do
      let(:channel_type) { 'GCHAT' }

      it 'returns true' do
        expect(service.send(:gchat_channel?)).to be true
      end
    end

    context 'when channel_type is slack' do
      let(:channel_type) { 'slack' }

      it 'returns false' do
        expect(service.send(:gchat_channel?)).to be false
      end
    end

    context 'when channel_type is a symbol' do
      let(:params) { super().merge(channel_type: :GCHAT) }

      it 'returns true via to_s conversion' do
        expect(service.send(:gchat_channel?)).to be true
      end
    end
  end

  describe '#thread_id_for_lookup (private)' do
    context 'when channel is not GCHAT' do
      let(:channel_type) { 'slack' }
      let(:channel_thread_id) { 'slack-thread-123' }

      it 'returns channel_thread_id directly' do
        expect(service.send(:thread_id_for_lookup)).to eq('slack-thread-123')
      end
    end

    context 'when channel is GCHAT' do
      let(:channel_type) { 'GCHAT' }
      let(:channel_thread_id) { nil }
      let(:params) do
        super().merge(
          channel_message_id: 'spaces/AAAA/messages/threadRoot.replyMsg',
          channel_thread_id: channel_thread_id
        )
      end

      it 'delegates to ThreadHelper.resolve_channel_thread_id' do
        expect(ServiceBot::Gchat::ThreadHelper).to receive(:resolve_channel_thread_id).with(
          channel_message_id: 'spaces/AAAA/messages/threadRoot.replyMsg',
          channel_thread_id: nil
        ).and_return('spaces/AAAA/threads/threadRoot')

        expect(service.send(:thread_id_for_lookup)).to eq('spaces/AAAA/threads/threadRoot')
      end
    end

    context 'when channel is GCHAT with existing channel_thread_id' do
      let(:channel_type) { 'GCHAT' }
      let(:channel_thread_id) { 'spaces/AAAA/threads/existing' }
      let(:params) do
        super().merge(
          channel_message_id: 'spaces/AAAA/messages/abc.def',
          channel_thread_id: channel_thread_id
        )
      end

      it 'passes both values to ThreadHelper' do
        expect(ServiceBot::Gchat::ThreadHelper).to receive(:resolve_channel_thread_id).with(
          channel_message_id: 'spaces/AAAA/messages/abc.def',
          channel_thread_id: 'spaces/AAAA/threads/existing'
        ).and_return('spaces/AAAA/threads/existing')

        expect(service.send(:thread_id_for_lookup)).to eq('spaces/AAAA/threads/existing')
      end
    end
  end

  describe '#ticket' do
    it 'finds threadable via ServicebotThread.non_auto_ticket' do
      service = described_class.new(params: params)
      result = service.send(:ticket)
      expect(ServicebotThread).to have_received(:non_auto_ticket)
      expect(result).to eq(ticket)
    end

    context 'when no thread exists' do
      before do
        non_auto_ticket_relation = double('non_auto_ticket_relation')
        allow(ServicebotThread).to receive(:non_auto_ticket).and_return(non_auto_ticket_relation)
        allow(non_auto_ticket_relation).to receive(:find_by).with(thread_id: channel_thread_id).and_return(nil)
      end

      it 'returns nil' do
        service = described_class.new(params: params)
        expect(service.send(:ticket)).to be_nil
      end
    end
    context 'when channel is GCHAT' do
      let(:channel_type) { 'GCHAT' }
      let(:channel_thread_id) { nil }
      let(:channel_message_id) { 'spaces/AAAA/messages/abc.abc' }
      let(:resolved_thread) { 'spaces/AAAA/threads/abc' }

      let(:params) do
        super().merge(
          channel_message_id: channel_message_id,
          channel_thread_id: channel_thread_id
        )
      end

      before do
        allow(ServiceBot::Gchat::ThreadHelper).to receive(:resolve_channel_thread_id).with(
          channel_message_id: channel_message_id,
          channel_thread_id: channel_thread_id
        ).and_return(resolved_thread)

        non_auto_ticket_relation = double('non_auto_ticket_relation')
        allow(ServicebotThread).to receive(:non_auto_ticket).and_return(non_auto_ticket_relation)
        allow(non_auto_ticket_relation).to receive(:find_by)
          .with(thread_id: resolved_thread)
          .and_return(instance_double(ServicebotThread, threadable: ticket))
      end

      it 'looks up ServicebotThread by resolved thread id' do
        expect(described_class.new(params: params).send(:ticket)).to eq(ticket)
      end
    end
  end
end
