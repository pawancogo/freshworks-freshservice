# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::Notifications::Dm::TicketReply, type: :unit do
  include TicketHelper
  include NoteHelper

  before do
    @account.main_portal_from_cache.make_current
    @requester = add_new_user(@account, { active: true })
    @requester.make_current
    allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return({})
    allow_any_instance_of(Account).to receive_messages(va_summarize_enabled?: false)
    allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return(true)
  end

  let(:ticket) { create_ticket(requester_id: @requester.id, responder_id: @agent.id) }

  describe '#initialize' do
    it 'stores the params' do
      params = { object_id: 1, options: { doer_id: @agent.id } }
      notifier = described_class.new(params: params)
      expect(notifier.instance_variable_get(:@params)).to eq(params)
    end
  end

  describe '#call' do
    context 'when note type is ticket reply' do
      it 'builds GCHAT payload with cards' do
        note = create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'Reply body' })
        notifier = described_class.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
        gchat = notifier.send(:reply_payload).dig(:body, 'GCHAT')
        expect(gchat).to be_a(Hash)
        expect(gchat['cards']).to be_present
        expect(gchat['cards'].first['cardId']).to eq('ticketReply')
      end

      it 'invokes PostMessage for reply and checks attachment' do
        note = create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'Reply body' })
        expect(ServiceBot::Actions::PostMessage).to receive(:new).at_least(:once).and_return(double(call: true))
        described_class.new(params: { object_id: note.id, options: { doer_id: @agent.id } }).call
      end
    end

    context 'when object_id is invalid' do
      it 'returns nil without posting' do
        expect(ServiceBot::Actions::PostMessage).not_to receive(:new)
        result = described_class.new(params: { object_id: nil, options: { doer_id: @agent.id } }).call
        expect(result).to be_nil
      end
    end

    context 'when note exists but notable (ticket) is nil' do
      it 'returns nil without posting' do
        note = create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'Reply body' })
        allow_any_instance_of(described_class).to receive(:note).and_return(double(notable: nil, id: note.id))
        expect(ServiceBot::Actions::PostMessage).not_to receive(:new)
        result = described_class.new(params: { object_id: note.id, options: { doer_id: @agent.id } }).call
        expect(result).to be_nil
      end
    end
  end

  describe '#send_attachment_notification (private)' do
    let(:note) { create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'Reply body' }) }
    let(:notifier) { described_class.new(params: { object_id: note.id, options: { doer_id: @agent.id } }) }

    context 'when note is not a document' do
      it 'does not post an attachment message' do
        allow(notifier).to receive(:note).and_return(double(document?: false, notable: ticket))
        expect(ServiceBot::Actions::PostMessage).not_to receive(:new)
        notifier.send(:send_attachment_notification)
      end
    end

    context 'when note is a document but attachment is not supported' do
      it 'does not post an attachment message' do
        allow(notifier).to receive(:note).and_return(double(document?: true, notable: ticket))
        allow_any_instance_of(ServiceBot::Gchat::CurrentWorkspace).to receive(:attachment_not_supported?).and_return(true)
        expect(ServiceBot::Actions::PostMessage).not_to receive(:new)
        notifier.send(:send_attachment_notification)
      end
    end

    context 'when note is a document and attachment is supported' do
      it 'posts an attachment message via PostMessage' do
        mock_attachment = double(attachment_url_for_api: 'https://example.com/file.pdf')
        mock_doc = double(attachment: mock_attachment)
        mock_note = double(document?: true, notable: ticket, requested_document: mock_doc,
                           as_blueprint: { body: 'test' }, id: note.id)
        allow(notifier).to receive(:note).and_return(mock_note)
        allow_any_instance_of(ServiceBot::Gchat::CurrentWorkspace).to receive(:attachment_not_supported?).and_return(false)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: true))
        notifier.send(:send_attachment_notification)
      end
    end
  end

  describe '#reply_payload (private)' do
    let(:note) { create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'Reply body' }) }
    let(:notifier) { described_class.new(params: { object_id: note.id, options: { doer_id: @agent.id } }) }

    context 'when dm_thread_support? is false' do
      before { allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false) }

      it 'returns va_notification payload' do
        payload = notifier.send(:reply_payload)
        expect(payload).to be_a(Hash)
        expect(payload[:body]).to be_present
      end
    end

    context 'when dm_thread_support? is true' do
      before { allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true) }

      it 'returns gen_ai_notification payload with thread context' do
        payload = notifier.send(:reply_payload)
        expect(payload).to be_a(Hash)
        expect(payload).to have_key(:reference_id)
      end
    end
  end

  describe '#channel_context (private)' do
    let(:note) { create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'Reply body' }) }
    let(:notifier) { described_class.new(params: { object_id: note.id, options: { doer_id: @agent.id } }) }

    it 'returns user_email and GCHAT channel_type' do
      ctx = notifier.send(:channel_context)
      expect(ctx[:user_email]).to eq(@requester.email)
      expect(ctx[:channel_type]).to eq('GCHAT')
    end
  end

  describe '#template_name (private)' do
    let(:note) { create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'Reply body' }) }
    let(:notifier) { described_class.new(params: { object_id: note.id, options: { doer_id: @agent.id } }) }

    context 'when note is a document' do
      it 'returns :gchat_ticket_document_reply' do
        allow(notifier).to receive(:note).and_return(double(document?: true, notable: ticket))
        expect(notifier.send(:template_name)).to eq(:gchat_ticket_document_reply)
      end
    end

    context 'when note is not a document' do
      it 'returns :gchat_ticket_reply' do
        allow(notifier).to receive(:note).and_return(double(document?: false, notable: ticket))
        expect(notifier.send(:template_name)).to eq(:gchat_ticket_reply)
      end
    end
  end

  describe '#doer (private)' do
    let(:note) { create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'Reply body' }) }

    context 'when doer_id matches an existing user' do
      it 'returns the matching user' do
        notifier = described_class.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
        expect(notifier.send(:doer)).to eq(@agent)
      end
    end

    context 'when doer_id does not match any user' do
      it 'falls back to system_user_from_cache' do
        system_user = @account.system_user_from_cache
        notifier = described_class.new(params: { object_id: note.id, options: { doer_id: -999 } })
        expect(notifier.send(:doer)).to eq(system_user)
      end
    end

    it 'is memoized' do
      notifier = described_class.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
      first = notifier.send(:doer)
      second = notifier.send(:doer)
      expect(first).to equal(second)
    end
  end

  describe '#note (private)' do
    it 'finds a visible note by object_id' do
      note = create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'Reply body' })
      notifier = described_class.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
      expect(notifier.send(:note)).to eq(note)
    end

    it 'returns nil for non-existent object_id' do
      notifier = described_class.new(params: { object_id: -1, options: { doer_id: @agent.id } })
      expect(notifier.send(:note)).to be_nil
    end

    it 'is memoized' do
      note = create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'Reply body' })
      notifier = described_class.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
      first = notifier.send(:note)
      second = notifier.send(:note)
      expect(first).to equal(second)
    end
  end

  describe '#ticket (private)' do
    it 'returns the notable from the note' do
      note = create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'Reply body' })
      notifier = described_class.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
      expect(notifier.send(:ticket)).to eq(ticket)
    end

    it 'is memoized' do
      note = create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'Reply body' })
      notifier = described_class.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
      first = notifier.send(:ticket)
      second = notifier.send(:ticket)
      expect(first).to equal(second)
    end
  end

  describe '#gen_ai_notification (private)' do
    context 'when gchat dm thread support is enabled with a gchat thread' do
      it 'sets realm_thread_id on payload' do
        allow_any_instance_of(Account).to receive_messages(va_summarize_enabled?: true)
        note = create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'threaded' })
        ServicebotThread.create!(
          user_id: @requester.id,
          threadable: ticket,
          channel: 'gchat',
          thread_id: 'gchat-thread-1',
          scope: 'dm_scope'
        )
        notifier = described_class.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
        payload = notifier.send(:reply_payload)
        expect(payload[:realm_thread_id]).to eq('gchat-thread-1')
      end
    end

    context 'when no gchat thread exists' do
      it 'includes a reference_id for new thread creation' do
        allow_any_instance_of(Account).to receive_messages(va_summarize_enabled?: true)
        note = create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'no thread' })
        notifier = described_class.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
        payload = notifier.send(:reply_payload)
        expect(payload[:reference_id]).to be_present
      end
    end
  end

  describe '#va_template_params (private)' do
    it 'returns note data, buttons, and doer_name' do
      note = create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'Reply body' })
      notifier = described_class.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
      params = notifier.send(:va_template_params)
      expect(params).to have_key(:note)
      expect(params).to have_key(:buttons)
      expect(params).to have_key(:doer_name)
      expect(params[:doer_name]).to eq(@agent.name)
    end
  end
end
