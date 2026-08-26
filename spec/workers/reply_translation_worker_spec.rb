# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Ticket::ReplyTranslationWorker do
  include TicketHelper
  include NoteHelper
  include ConvStoreHelper

  it { is_expected.to be_retryable 0 }

  it { is_expected.to be_processed_in :ticket_reply_translation }

  describe '#call' do
    before do
      fc_proxy = double('FreshconnectProxy')
      allow(VirtualAgent::FreshconnectProxy).to receive(:new).with(
        hash_including(handler_type: :freshconnect)
      ).and_return(fc_proxy)
      allow(fc_proxy).to receive(:call).and_return(double(body: {}))
    end

    it 'ReplyTranslationHandler for new ticket' do
      ticket = create_ticket
      reply = create_note({ source: 0,
                               ticket_id: ticket.id,
                               body: 'Reply in english language',
                               user_id: @agent.id
                             })
      args = { reply_id: reply.id, translated_body_html: 'réponse en anglais', options: { skip_survey: true } }
      stub_conv_store_tkt_create(ticket, reply)
      Ticket::ReplyTranslationWorker.new.perform(args)
      expect(reply.reload.conv_store_id).not_to be_nil
      expect(ticket.reload.conv_store_id).not_to be_nil
    end

    it 'ReplyTranslationHandler for existing ticket' do
      ticket = create_ticket
      reply = create_note({ source: 0,
                               ticket_id: ticket.id,
                               body: 'Reply in english language',
                               user_id: @agent.id
                             })
      args = { reply_id: reply.id, translated_body_html: 'réponse en anglais', options: { skip_survey: true } }
      allow_any_instance_of(Helpdesk::Ticket).to receive(:conv_store_id).and_return(rand(10**12))
      stub_conv_store_note_create(reply)
      Ticket::ReplyTranslationWorker.new.perform(args)
      expect(reply.reload.conv_store_id).not_to be_nil
      stub_conv_store_note_fetch(reply)
      expect(reply.translated_body_html).to eq('réponse en anglais')
    end

    it 'ReplyTranslationHandler for error response' do
      ticket = create_ticket
      reply = create_note({ source: 0,
                            ticket_id: ticket.id,
                            body: 'Reply in english language',
                            user_id: @agent.id
                          })
      args = { reply_id: reply.id, translated_body_html: 'réponse en anglais', options: { skip_survey: true } }
      allow(ConversationStore::Service).to receive(:call).with(
        action: :create_conversation,
        conv: instance_of(Helpdesk::Ticket),
        msg: instance_of(Helpdesk::Note),
        options: anything
      ).and_return(fd_response_builder(status: 400, body:{}))
      Ticket::ReplyTranslationWorker.new.perform(args)
      expect(reply.reload.conv_store_id).to be_nil
    end
  end
end
