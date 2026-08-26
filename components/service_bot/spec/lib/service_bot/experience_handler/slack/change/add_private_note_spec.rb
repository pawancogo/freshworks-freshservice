# frozen_string_literal: true

require 'spec_helper'
require_relative './change_conversation_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Slack::Change::AddPrivateNote do
  include Itil::ChangeHelper
  include ChangeConversationHelper

  before do
    @agent.make_current
  end

  describe '#call' do
    context 'when required params are sent and not has_change_permission?' do
      it 'opens the conversation form successfully ' do
        allow_any_instance_of(User).to receive(:has_change_permission?).and_return(false)
        allow_any_instance_of( ServiceBot::ExperienceHandler::Slack::Change::OpenChangeConversationModal).to receive(:call).and_return('change_form')
        ServiceBot::ExperienceHandler::Slack::Change::AddPrivateNote.new(params: private_note_params({ticket: create_change})).call
      end
    end

    context 'when required params are sent' do
      it 'opens the conversation form successfully' do
        allow_any_instance_of( ServiceBot::ExperienceHandler::Slack::Change::OpenChangeConversationModal).to receive(:call).and_return('change_form')
        ServiceBot::ExperienceHandler::Slack::Change::AddPrivateNote.new(params: private_note_params({ticket: create_change})).call
      end
    end

    context 'when user not have proper access' do
      it 'send error view' do
        allow_any_instance_of(ServiceBot::Actions::ButtonAccessHelper).to receive(:agent_change_access?).and_return(false)
        obj = ServiceBot::ExperienceHandler::Slack::Change::AddPrivateNote.new(params: private_note_params({ticket: create_change})).call
        expect(obj.deep_symbolize_keys!).to eq(no_access)
      end
    end

    context 'when note body is empty' do
      it 'does not create note' do
        allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::ModalStateHelper).to receive(:textbox_value).and_return(nil)
        allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::ModalStateHelper).to receive(:state).and_return({  })
        change_ticket = create_change
        ServiceBot::ExperienceHandler::Slack::Change::AddPrivateNote.new(params: reply_note_params({ticket: change_ticket})).call
        expect(change_ticket.notes.size).to eq(0)
      end
    end
  end
end
