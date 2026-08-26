# frozen_string_literal: true
require 'spec_helper'
require_relative './change_conversation_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Slack::Change::OpenChangeConversationModal do
  include Itil::ChangeHelper
  include ChangeConversationHelper

  before do
    @agent.make_current
  end

  describe '#call' do
    context 'when conversations are present to the given ticket id' do
      it 'opens open conversation form template' do
        change_ticket = create_change
        create_change_note(user_id: @agent.id, change_id: change_ticket.id)
        open_change_conversation_form = ServiceBot::ExperienceHandler::Slack::Change::OpenChangeConversationModal.new(params: params(change_ticket)).call
        expect(open_change_conversation_form.deep_symbolize_keys!).to eq(conversation_view(change_ticket))
      end

    end

    context 'when conversations are present with year ago note dates' do
      it 'opens open conversation form template' do
        change_ticket = create_change
        create_change_note(user_id: @agent.id, change_id: change_ticket.id, created_at: Time.now.utc.years_ago(1))
        open_change_conversation_form = ServiceBot::ExperienceHandler::Slack::Change::OpenChangeConversationModal.new(params: params(change_ticket)).call
        expect(open_change_conversation_form.deep_symbolize_keys!).to eq(conversation_view(change_ticket))
      end
    end

    context 'when user do not have access to the ticket' do
      it 'it will send error view' do
        requester = add_new_user(@account, { active: true })
        requester.make_current
        change_ticket = create_change
        open_change_conversation_form = ServiceBot::ExperienceHandler::Slack::Change::OpenChangeConversationModal.new(params: params(change_ticket)).call
        expect(open_change_conversation_form.deep_symbolize_keys!).to eq(no_access)
      end
    end

    context 'when ticket is deleted' do
      it 'it will send error view' do
        allow_any_instance_of(Itil::Change).to receive(:display_id).and_return(nil)
        open_change_conversation_form = ServiceBot::ExperienceHandler::Slack::Change::OpenChangeConversationModal.new(params: params(create_change)).call
        expect(open_change_conversation_form.deep_symbolize_keys!).to eq(no_ticket)
      end
    end
  end
end
