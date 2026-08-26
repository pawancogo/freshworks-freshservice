# frozen_string_literal: true

require 'spec_helper'
require_relative './change_conversation_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Slack::Change::AddReply do
  include Itil::ChangeHelper
  include ChangeConversationHelper

  before do
    @agent.make_current
  end

  describe '#call' do
    context 'when required params are sent' do
      it 'opens the conversation form' do
        allow_any_instance_of( ServiceBot::ExperienceHandler::Slack::Change::OpenChangeConversationModal).to receive(:call).and_return('change_form')
        ServiceBot::ExperienceHandler::Slack::Change::AddReply.new(params: reply_note_params({ticket: create_change})).call
      end
    end

    context 'when user not have proper access' do
      it 'send error view' do
        allow_any_instance_of(ServiceBot::Actions::ButtonAccessHelper).to receive(:agent_change_access?).and_return(false)
        obj = ServiceBot::ExperienceHandler::Slack::Change::AddReply.new(params: reply_note_params({ticket: create_change})).call
        expect(obj.deep_symbolize_keys!).to eq(no_access)
      end
    end

    context 'when note body is empty' do
      it 'does not create note' do
        allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::ModalStateHelper).to receive(:textbox_value).and_return(nil)
        allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::ModalStateHelper).to receive(:textbox_value).and_return(nil)
        change_ticket = create_change
        ServiceBot::ExperienceHandler::Slack::Change::AddReply.new(params: reply_note_params({ticket: change_ticket})).call
        expect(change_ticket.notes.size).to eq(0)
      end
    end
  end
end
