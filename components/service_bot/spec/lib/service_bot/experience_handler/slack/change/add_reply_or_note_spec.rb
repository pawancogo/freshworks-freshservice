# frozen_string_literal: true
require 'spec_helper'
require_relative './change_conversation_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Slack::Change::AddReplyOrNote do
  include ChangeConversationHelper
  include Itil::ChangeHelper

  describe '#call' do
    context 'when conversations are present to the given ticket id' do
      it 'opens open conversation form template with private notes' do
        allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::Change::AddPrivateNote).to receive(:call).and_return('private')
        open_change_conversation_form = ServiceBot::ExperienceHandler::Slack::Change::AddReplyOrNote.new(params: private_note_params({ticket: create_change}))
        open_change_conversation_form.call
        expect(open_change_conversation_form.send(:action_type)).to eq(:add_private_note)
      end
    end

    context 'when conversations are present to the given ticket id' do
      it 'opens open conversation form template with public notes' do
        allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::Change::AddReply).to receive(:call).and_return('public')
        open_change_conversation_form = ServiceBot::ExperienceHandler::Slack::Change::AddReplyOrNote.new(params: reply_note_params({ticket: create_change}))
        open_change_conversation_form.call
        expect(open_change_conversation_form.send(:action_type)).to eq(:add_reply)
      end
    end
  end
end
