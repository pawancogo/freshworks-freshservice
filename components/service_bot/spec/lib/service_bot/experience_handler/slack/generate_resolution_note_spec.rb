# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::ExperienceHandler::Slack::GenerateResolutionNote, type: :unit do
  include TicketHelper

  before do
    @agent.make_current
  end

  let(:thread_id) { '1633336726.000800' }
  let(:workspace_id) { 'T029NCQJDAA' }
  let(:ticket) { create_ticket(status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id) }

  let(:workspace_double) do
    double('CurrentWorkspace', configs: { 'auto_incident_creation' => true })
  end

  let(:params) do
    {
      channel_context: {
        channel_thread_id: thread_id,
        channel_unique_id: workspace_id,
        group_whitelist_state: 1
      }
    }.with_indifferent_access
  end

  describe '#call' do
    before do
      allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_auto_incident_creation?).and_return(true)
      allow_any_instance_of(Account).to receive(:mee_agent_live_handover?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:mee_channel_form_filling_disabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).with(workspace_id: workspace_id).and_return(workspace_double)
    end

    context 'when should_generate_resolution_notes? is true' do
      before do
        allow_any_instance_of(Account).to receive(:ticket_resolution_notes_enabled?).and_return(true)
      end

      it 'triggers resolution note generation' do
        ServicebotThread.create!(
          user_id: @agent.id,
          threadable: ticket,
          thread_id: thread_id,
          channel: :slack,
          scope: :group_scope,
          meta: { auto_ticket: true }
        )

        resolution_notes_double = instance_double(ServiceBot::Freddy::ResolutionNotes)
        allow(ServiceBot::Freddy::ResolutionNotes).to receive(:new).with(ticket: ticket).and_return(resolution_notes_double)
        expect(resolution_notes_double).to receive(:call)

        described_class.new(params).call
      end

      it 'logs error and does not raise when resolution note generation fails' do
        ServicebotThread.create!(
          user_id: @agent.id,
          threadable: ticket,
          thread_id: thread_id,
          channel: :slack,
          scope: :group_scope,
          meta: { auto_ticket: true }
        )

        resolution_notes_double = instance_double(ServiceBot::Freddy::ResolutionNotes)
        allow(ServiceBot::Freddy::ResolutionNotes).to receive(:new).with(ticket: ticket).and_return(resolution_notes_double)
        allow(resolution_notes_double).to receive(:call).and_raise(StandardError.new('Resolution notes generation failed'))

        expect(Rails.logger).to receive(:error).with(/Failed to trigger resolution notes generation: Resolution notes generation failed, auto_ticket: #{ticket.id}, account_id: #{@account.id}/)

        expect { described_class.new(params).call }.not_to raise_error
      end

      it 'logs error with nil auto_ticket when threadable is destroyed during error' do
        ServicebotThread.create!(
          user_id: @agent.id,
          threadable: ticket,
          thread_id: thread_id,
          channel: :slack,
          scope: :group_scope,
          meta: { auto_ticket: true }
        )

        handler = described_class.new(params)
        allow(handler).to receive(:auto_ticket).and_return(ticket, ticket, nil)
        resolution_notes_double = instance_double(ServiceBot::Freddy::ResolutionNotes)
        allow(ServiceBot::Freddy::ResolutionNotes).to receive(:new).with(ticket: ticket).and_return(resolution_notes_double)
        allow(resolution_notes_double).to receive(:call).and_raise(StandardError.new('Resolution notes generation failed'))
        expect(Rails.logger).to receive(:error).with(/Failed to trigger resolution notes generation: Resolution notes generation failed, auto_ticket: , account_id: #{@account.id}/)

        expect { handler.call }.not_to raise_error
      end
    end

    context 'when should_generate_resolution_notes? is false' do
      before do
        allow_any_instance_of(Account).to receive(:ticket_resolution_notes_enabled?).and_return(false)
      end

      it 'does not trigger resolution note generation' do
        ServicebotThread.create!(
          user_id: @agent.id,
          threadable: ticket,
          thread_id: thread_id,
          channel: :slack,
          scope: :group_scope,
          meta: { auto_ticket: true }
        )

        expect(ServiceBot::Freddy::ResolutionNotes).not_to receive(:new)

        described_class.new(params).call
      end
    end
  end
end
