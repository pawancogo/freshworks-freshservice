# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Services::AutoTicketReplyCreator, type: :unit do
  include TicketHelper

  before { @agent.make_current }
  before_all do
    @agent.make_current
  end

  let(:params) do
    {
      query_text: 'Need help with printer',
      channel_context: {
        markdown_text: 'Need help with printer',
        channel_thread_id: '1234567.000100',
        channel_unique_id: 'WORKSPACE123',
        group_whitelist_state: 1,
        is_parent_message: false
      },
      responses: [
        { intent_type: 'solution_articles' }
      ]
    }.with_indifferent_access
  end

  describe '#call' do
    context 'when excluded_intent is true' do
      it 'returns early for static_actions intent' do
        excluded_params = params.deep_merge(responses: [{ intent_type: 'static_actions' }])
        creator = described_class.new(params: excluded_params)
        expect(creator).not_to receive(:add_ticket_reply)
        creator.call
      end

      it 'returns early for loading intent' do
        excluded_params = params.deep_merge(responses: [{ intent_type: 'loading' }])
        creator = described_class.new(params: excluded_params)
        expect(creator).not_to receive(:add_ticket_reply)
        creator.call
      end

      it 'returns early for error intent' do
        excluded_params = params.deep_merge(responses: [{ intent_type: 'error' }])
        creator = described_class.new(params: excluded_params)
        expect(creator).not_to receive(:add_ticket_reply)
        creator.call
      end
    end

    context 'when add_reply? is false' do
      it 'returns early when va_auto_incident_creation_enabled is false' do
        creator = described_class.new(params: params)
        allow(creator).to receive(:va_auto_incident_creation_enabled?).and_return(false)
        expect(creator).not_to receive(:add_ticket_reply)
        creator.call
      end

      it 'returns early when slack_thread is nil' do
        creator = described_class.new(params: params)
        allow(creator).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        allow(creator).to receive(:slack_thread).and_return(nil)
        expect(creator).not_to receive(:add_ticket_reply)
        creator.call
      end

      it 'returns early when reply_text is blank' do
        blank_params = params.deep_dup
        blank_params[:channel_context][:markdown_text] = nil
        blank_params[:query_text] = nil
        creator = described_class.new(params: blank_params)
        allow(creator).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        allow(creator).to receive(:slack_thread).and_return(double('Thread'))
        expect(creator).not_to receive(:add_ticket_reply)
        creator.call
      end

      it 'returns early when is_parent_message is true' do
        parent_params = params.deep_merge(channel_context: { is_parent_message: true })
        creator = described_class.new(params: parent_params)
        expect(creator).not_to receive(:add_ticket_reply)
        creator.call
      end
    end

    context 'when all conditions are met' do
      it 'builds and saves note to auto ticket' do
        ticket = create_ticket(status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id)
        slack_thread = double('SlackThread', threadable: ticket)
        note_double = double('Note')
        allow(note_double).to receive(:save_note).and_return(true)

        creator = described_class.new(params: params)
        allow(creator).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        allow(creator).to receive(:slack_thread).and_return(slack_thread)
        allow(creator).to receive(:auto_ticket).and_return(ticket)
        allow(ticket.notes).to receive(:build).and_return(note_double)
        allow(creator).to receive(:associate_attachments_to_model)

        creator.call

        expect(ticket.notes).to have_received(:build)
        expect(note_double).to have_received(:save_note)
      end
    end
  end

  describe '#reply_text' do
    it 'returns markdown_text when present' do
      creator = described_class.new(params: params)
      expect(creator.send(:reply_text)).to eq('Need help with printer')
    end

    it 'falls back to query_text when markdown_text is nil' do
      fallback_params = params.deep_dup
      fallback_params[:channel_context][:markdown_text] = nil
      fallback_params[:query_text] = 'Fallback query'
      creator = described_class.new(params: fallback_params)
      expect(creator.send(:reply_text)).to eq('Fallback query')
    end
  end

  describe '#group_whitelist_state' do
    it 'returns group_whitelist_state when present' do
      creator = described_class.new(params: params)
      expect(creator.send(:group_whitelist_state)).to eq(1)
    end

    it 'returns 0 when group_whitelist_state is nil' do
      no_whitelist_params = params.deep_dup
      no_whitelist_params[:channel_context].delete(:group_whitelist_state)
      creator = described_class.new(params: no_whitelist_params)
      expect(creator.send(:group_whitelist_state)).to eq(0)
    end
  end

  describe '#workspace_id' do
    it 'returns channel_unique_id from params' do
      creator = described_class.new(params: params)
      expect(creator.send(:workspace_id)).to eq('WORKSPACE123')
    end
  end

  describe '#parent_message?' do
    it 'returns true when is_parent_message is true' do
      parent_params = params.deep_merge(channel_context: { is_parent_message: true })
      creator = described_class.new(params: parent_params)
      expect(creator.send(:parent_message?)).to be true
    end

    it 'returns false when is_parent_message is false' do
      creator = described_class.new(params: params)
      expect(creator.send(:parent_message?)).to be false
    end
  end

  describe '#intent_type' do
    it 'returns intent_type from responses' do
      creator = described_class.new(params: params)
      expect(creator.send(:intent_type)).to eq('solution_articles')
    end
  end

  describe '#add_ticket_reply' do
    context 'when va_auto_incident_creation_enabled is false' do
      it 'returns early without creating note' do
        creator = described_class.new(params: params)
        allow(creator).to receive(:va_auto_incident_creation_enabled?).and_return(false)
        expect(creator).not_to receive(:auto_ticket_note_attributes)
        creator.send(:add_ticket_reply)
      end
    end

    context 'when auto_ticket is nil' do
      it 'returns early without creating note' do
        creator = described_class.new(params: params)
        allow(creator).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        allow(creator).to receive(:auto_ticket).and_return(nil)
        expect(creator).not_to receive(:auto_ticket_note_attributes)
        creator.send(:add_ticket_reply)
      end
    end

    context 'when note save fails' do
      it 'logs error and does not raise exception' do
        ticket = create_ticket(status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id)
        note_double = double('Note')
        allow(note_double).to receive(:save_note).and_raise(StandardError, 'Save failed')

        creator = described_class.new(params: params)
        allow(creator).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        allow(creator).to receive(:auto_ticket).and_return(ticket)
        allow(ticket.notes).to receive(:build).and_return(note_double)
        allow(creator).to receive(:associate_attachments_to_model)
        allow(Rails.logger).to receive(:error)

        expect { creator.send(:add_ticket_reply) }.not_to raise_error
        expect(Rails.logger).to have_received(:error).with(/Failed to save note to auto ticket/)
      end
    end
  end

  describe '#note_body_html' do
    it 'converts markdown to html' do
      creator = described_class.new(params: params)
      allow(MarkdownUtils).to receive(:markdown_to_html).with('Need help with printer').and_return('<p>Need help with printer</p>')
      expect(creator.send(:note_body_html)).to eq('<p>Need help with printer</p>')
    end

    it 'returns empty string when cleaned_reply_text is blank' do
      blank_params = params.deep_dup
      blank_params[:channel_context][:markdown_text] = ''
      blank_params[:query_text] = ''
      creator = described_class.new(params: blank_params)
      expect(creator.send(:note_body_html)).to eq('')
    end
  end

  describe '#cleaned_reply_text' do
    it 'strips slack archive links from reply text' do
      params_with_link = params.deep_dup
      params_with_link[:channel_context][:markdown_text] = 'help me [https://workspace.slack.com/archives/C123/p456](https://workspace.slack.com/archives/C123/p456)'
      creator = described_class.new(params: params_with_link)
      expect(creator.send(:cleaned_reply_text)).to eq('help me')
    end

    it 'returns empty string when only slack archive link is present' do
      params_with_only_link = params.deep_dup
      params_with_only_link[:channel_context][:markdown_text] = '[https://workspace.slack.com/archives/C123/p456](https://workspace.slack.com/archives/C123/p456)'
      creator = described_class.new(params: params_with_only_link)
      expect(creator.send(:cleaned_reply_text)).to eq('')
    end
  end

  describe '#add_reply?' do
    context 'when reply_text is blank but processed_attachments is present' do
      it 'returns true' do
        params_with_attachments = params.deep_dup
        params_with_attachments[:channel_context][:markdown_text] = ''
        params_with_attachments[:query_text] = ''
        params_with_attachments[:responses] = [{
          intent_type: 'unknown',
          intent_meta: {
            attachment_processing_summary: {
              processed_attachments: [{ id: 'F123', file_name: 'image.png', file_size: 1234 }]
            }
          }
        }]
        creator = described_class.new(params: params_with_attachments)
        allow(creator).to receive(:va_auto_incident_creation_enabled?).and_return(true)
        allow(creator).to receive(:slack_thread).and_return(double('Thread'))
        expect(creator.send(:add_reply?)).to be true
      end
    end
  end
end
