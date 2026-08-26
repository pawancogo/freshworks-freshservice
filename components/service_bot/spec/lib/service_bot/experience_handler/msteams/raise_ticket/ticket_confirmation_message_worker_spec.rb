# frozen_string_literal: true
require 'spec_helper'
require_relative './raise_ticket_payload_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::TicketConfirmationMessageWorker do
  include RaiseTicketPayloadHelper

  before(:each) do
    @account.make_current
    @agent.make_current
  end

  def ticket_params
    { user_id: @agent.id }
  end

  def worker_payload(action_id)
    payload({ action_id: action_id }).merge(ticket_params)
  end

  context 'when form is valid and scope is group' do
    it 'calls ServiceBot::ExperienceHandler::Msteams::TicketConfirmation::Group' do
      allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::TicketConfirmation::Group).to receive(:call).and_return('group')
      submit_ticket = ServiceBot::ExperienceHandler::Msteams::TicketConfirmationMessageWorker.new.perform(worker_payload("FS_SERVICE_BOT_MSTEAMS_RAISE_A_TICKET_IN_GROUP"))
      expect(submit_ticket).to eq('group')
    end
  end

  context 'when form is valid and scope is dm' do
    it 'calls ServiceBot::ExperienceHandler::Msteams::TicketConfirmation::Dm' do
      allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::TicketConfirmation::Dm).to receive(:call).and_return('Dm')
      submit_ticket = ServiceBot::ExperienceHandler::Msteams::TicketConfirmationMessageWorker.new.perform(worker_payload("FS_SERVICE_BOT_MSTEAMS_RAISE_A_TICKET_IN_DM"))
      expect(submit_ticket).to eq('Dm')
    end
  end
end
