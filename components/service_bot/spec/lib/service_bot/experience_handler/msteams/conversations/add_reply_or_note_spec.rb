# frozen_string_literal: true
require 'spec_helper'
require_relative './conversations_payload_params_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::Conversations::AddReplyOrNote do
  include TicketHelper
  include ConversationsPayloadParamsHelper

  before do
    @agent.make_current
    @ticket = create_ticket
  end

  describe '#call' do
    context 'when conversations are present to the given ticket id' do
      it 'opens open conversation form template' do
        open_conversation_form = ServiceBot::ExperienceHandler::Msteams::Conversations::AddReplyOrNote.new(params: open_conversation_form_params({ ticket_id: @ticket.display_id, is_private_note: true }))
        open_conversation_form.call
        expect(open_conversation_form.send(:action_type)).to eq(:add_private_note)
      end
    end

    context 'when conversations are present to the given ticket id' do
      it 'opens open conversation form template' do
        open_conversation_form = ServiceBot::ExperienceHandler::Msteams::Conversations::AddReplyOrNote.new(params: open_conversation_form_params({ ticket_id: @ticket.display_id }))
        open_conversation_form.call
        expect(open_conversation_form.send(:action_type)).to eq(:add_ticket_reply)
      end
    end

    context 'when public reply is added to the given ticket id' do
      it 'opens open conversation form template' do
        open_conversation_form = ServiceBot::ExperienceHandler::Msteams::Conversations::AddReplyOrNote.new(params: open_conversation_form_params({ ticket_id: @ticket.display_id, is_private_note: "" }))
        expect(open_conversation_form.send(:action_type)).to eq(:add_ticket_reply)
      end
    end

    context 'when ticket reply is added in group scope' do
      it 'locale is set to default' do
        I18n.locale = :de
        open_conversation_form = ServiceBot::ExperienceHandler::Msteams::Conversations::AddReplyOrNote.new(params: open_conversation_form_params({ ticket_id: @ticket.display_id, default_locale: true }))
        open_conversation_form.call
        expect(open_conversation_form.send(:default_locale?)).to be true
        expect(I18n.locale).to be :en
      end
    end

    context 'when ticket reply is added in DM scope' do
      it 'locale is not set to default' do
        I18n.locale = :de
        open_conversation_form = ServiceBot::ExperienceHandler::Msteams::Conversations::AddReplyOrNote.new(params: open_conversation_form_params({ ticket_id: @ticket.display_id }))
        open_conversation_form.call
        expect(open_conversation_form.send(:default_locale?)).to be nil
        expect(I18n.locale).to be :de
      ensure
        I18n.locale = I18n.default_locale
      end
    end
  end
end
