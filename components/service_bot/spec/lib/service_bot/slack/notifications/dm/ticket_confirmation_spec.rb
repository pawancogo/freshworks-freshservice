# frozen_string_literal: false
require 'spec_helper'

RSpec.describe ServiceBot::Slack::Notifications::Dm::TicketConfirmation do
  before do
    @agent.make_current
  end

  context 'when ticket created notification is received' do
    it 'calls confirmation message' do
      expect_any_instance_of(ServiceBot::Actions::ConfirmationMessage).to receive(:call).once
      ticket_confirmation = ServiceBot::Slack::Notifications::Dm::TicketConfirmation.new(params: {object_id: 1})
      ticket_confirmation.call
    end
  end
end
