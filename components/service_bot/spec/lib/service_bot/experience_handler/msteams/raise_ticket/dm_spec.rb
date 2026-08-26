# frozen_string_literal: true
require 'spec_helper'
require_relative './raise_ticket_payload_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::TicketConfirmation::Dm do
  include RaiseTicketPayloadHelper
  include TicketHelper

  before(:each) do
    @account.make_current
    @agent.make_current
  end

  def ticket_params
    { app_users: [profile: { profile_unique_id: @agent.email }], current_user_id: @agent.id, ticket_id: create_ticket.id }
  end

  def params
    payload({ scope: "personal" }).merge(ticket_params)
  end

  context 'When va_summarize is enabled and conversational_support_in_slack_channel is disabled' do
    context 'when TicketConfirmation in DM called' do
      it 'post ticket confirmation' do
        allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(false)
        expect_any_instance_of(ServiceBot::Msteams::Notifications::TicketUpdateNotification).to receive(:call).once
        ServiceBot::ExperienceHandler::Msteams::TicketConfirmation::Dm.new(params: params).call
      end

      it 'calls post message ' do
        allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(false)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: 'success'))
        ServiceBot::ExperienceHandler::Msteams::TicketConfirmation::Dm.new(params: params).call
      end
    end
  end

  context 'When :va_summarize is enabled and conversational_support_in_slack_channel is enabled' do
    before do
      allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
    end
    it 'posts conversational ticket creation message' do
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: 'success'))
      ServiceBot::ExperienceHandler::Msteams::TicketConfirmation::Dm.new(params: params).call
    end
  end
end
