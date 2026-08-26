# frozen_string_literal: true
require 'spec_helper'
require_relative './change_conversation_msteams_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::Change::AddReplyOrNote do
  include ChangeConversationMsteamsHelper

  describe '#call' do
    context 'when conversations are present to the given ticket id' do
      it 'opens open conversation form template' do
        allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Change::AddPrivateNote).to receive(:call).and_return('private')
        open_conversation_form = ServiceBot::ExperienceHandler::Msteams::Change::AddReplyOrNote.new(params: open_conversation_form_params({ is_private_note: true}))
        open_conversation_form.call
        expect(open_conversation_form.send(:action_type)).to eq(:add_private_note)
      end
    end

    context 'when conversations are present to the given ticket id' do
      it 'opens open conversation form template' do
        allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Change::AddReply).to receive(:call).and_return('public')
        open_conversation_form = ServiceBot::ExperienceHandler::Msteams::Change::AddReplyOrNote.new(params: open_conversation_form_params({}))
        open_conversation_form.call
        expect(open_conversation_form.send(:action_type)).to eq(:add_reply)
      end
    end

    context 'when public reply is added to the given ticket id' do
      it 'opens open conversation form template' do
        allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::Change::AddReply).to receive(:call).and_return('public')
        open_conversation_form = ServiceBot::ExperienceHandler::Msteams::Change::AddReplyOrNote.new(params: open_conversation_form_params(is_private_note: ""))
        expect(open_conversation_form.send(:action_type)).to eq(:add_reply)
      end
    end
  end
end
