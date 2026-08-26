# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::SkillCore::MigrationService, type: :service do
  let(:event) { 'skill_create_migration' }
  let(:payload) do
    {
      'ticket_id' => 123,
      'entities' => %w[laptop issues],
      'intent' => 'hardware_issue'
    }
  end
  let(:service) { described_class.new(event: event, payload: payload) }

  let(:account) { instance_double(Account, id: 456) }
  let(:ticket) do
    instance_double(
      Helpdesk::Ticket,
      id: 123,
      'skill_id=': nil,
      schema_less_ticket: schema_less_ticket
    )
  end
  let(:schema_less_ticket) { instance_double('SchemaLessTicket') }
  let(:skill_id) { 789 }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(ActiveRecord::Base).to receive(:transaction).and_yield
    allow(Rails.logger).to receive(:error)
    allow(SidekiqWorker).to receive(:enqueue)
  end

  describe '#assign_skill_to_ticket' do
    context 'when skill assignment is successful' do
      before do
        allow(service).to receive(:find_or_create_skill).and_return(skill_id)
        allow(schema_less_ticket).to receive(:text_tc04).and_return({})
        allow(schema_less_ticket).to receive(:update_columns).with(text_tc04: {})
      end

      it 'finds or creates a skill and assigns it to the ticket' do
        service.assign_skill_to_ticket(ticket)

        expect(service).to have_received(:find_or_create_skill)
        expect(ticket).to have_received(:skill_id=).with(skill_id)
      end

it 'updates the schema_less_ticket using update_columns' do
        service.assign_skill_to_ticket(ticket)

        expect(schema_less_ticket).to have_received(:update_columns).with(text_tc04: {})
      end

      it 'enqueues the SkillMigrationWorker with correct job arguments' do
        expected_job_args = {
          ticket_id: 123,
          skill_id: skill_id
        }

        service.assign_skill_to_ticket(ticket)

        expect(SidekiqWorker).to have_received(:enqueue).with(
          Karafka::SkillCore::SkillMigrationWorker,
          expected_job_args
        )
      end

      it 'executes all operations within a database transaction' do
        service.assign_skill_to_ticket(ticket)

        expect(ActiveRecord::Base).to have_received(:transaction)
      end

      it 'does not log any errors when successful' do
        service.assign_skill_to_ticket(ticket)

        expect(Rails.logger).not_to have_received(:error)
      end
    end

    context 'when an exception occurs during skill creation' do
      let(:error_message) { 'Database connection failed' }
      let(:exception) { StandardError.new(error_message) }

      before do
        allow(service).to receive(:find_or_create_skill).and_raise(exception)
      end

      it 'logs the error with detailed information and re-raises the exception' do
        expected_log_message = "Exception while assigning skill to ticket: #{ticket.id}, account_id: #{account.id}, skill_id: , message: #{error_message}"

        expect { service.assign_skill_to_ticket(ticket) }.to raise_error(StandardError, error_message)
        expect(Rails.logger).to have_received(:error).with(expected_log_message)
      end

      it 'does not enqueue the SkillMigrationWorker when an error occurs' do
        expect { service.assign_skill_to_ticket(ticket) }.to raise_error(StandardError)
        expect(SidekiqWorker).not_to have_received(:enqueue)
      end
    end

    context 'when an exception occurs during ticket saving' do
      let(:error_message) { 'Validation failed' }
      let(:exception) { ActiveRecord::RecordInvalid.new }

      before do
        allow(service).to receive(:find_or_create_skill).and_return(skill_id)
        allow(schema_less_ticket).to receive(:text_tc04).and_return({})
        allow(schema_less_ticket).to receive(:update_columns).with(text_tc04: {}).and_raise(exception)
        allow(exception).to receive(:message).and_return(error_message)
      end

      it 'logs the error with skill_id information and re-raises the exception' do
        expected_log_message = "Exception while assigning skill to ticket: #{ticket.id}, account_id: #{account.id}, skill_id: #{skill_id}, message: #{error_message}"

        expect { service.assign_skill_to_ticket(ticket) }.to raise_error(ActiveRecord::RecordInvalid)
        expect(Rails.logger).to have_received(:error).with(expected_log_message)
      end

      it 'does not enqueue the SkillMigrationWorker when save fails' do
        expect { service.assign_skill_to_ticket(ticket) }.to raise_error(ActiveRecord::RecordInvalid)
        expect(SidekiqWorker).not_to have_received(:enqueue)
      end
    end

    context 'when an exception occurs during worker enqueuing' do
      let(:error_message) { 'Sidekiq connection failed' }
      let(:exception) { StandardError.new(error_message) }

      before do
        allow(service).to receive(:find_or_create_skill).and_return(skill_id)
        allow(schema_less_ticket).to receive(:text_tc04).and_return({})
        allow(schema_less_ticket).to receive(:update_columns).with(text_tc04: {})
        allow(SidekiqWorker).to receive(:enqueue).and_raise(exception)
      end

      it 'logs the error after successful transaction completion and re-raises the exception' do
        expected_log_message = "Exception while assigning skill to ticket: #{ticket.id}, account_id: #{account.id}, skill_id: #{skill_id}, message: #{error_message}"

        expect { service.assign_skill_to_ticket(ticket) }.to raise_error(StandardError, error_message)
        expect(Rails.logger).to have_received(:error).with(expected_log_message)
      end

      it 'still completes the database transaction successfully before re-raising' do
        expect { service.assign_skill_to_ticket(ticket) }.to raise_error(StandardError)
        expect(ticket).to have_received(:skill_id=).with(skill_id)
        expect(schema_less_ticket).to have_received(:update_columns).with(text_tc04: {})
      end
    end

    context 'when skill_id is nil due to early failure' do
      let(:error_message) { 'Skill creation failed' }
      let(:exception) { StandardError.new(error_message) }

      before do
        # Simulate the case where find_or_create_skill fails before setting skill_id
        allow(service).to receive(:find_or_create_skill).and_raise(exception)
      end

      it 'logs the error with empty skill_id in the message and re-raises the exception' do
        expected_log_message = "Exception while assigning skill to ticket: #{ticket.id}, account_id: #{account.id}, skill_id: , message: #{error_message}"

        expect { service.assign_skill_to_ticket(ticket) }.to raise_error(StandardError, error_message)
        expect(Rails.logger).to have_received(:error).with(expected_log_message)
      end
    end

    context 'when skill assignment is partially successful' do
      before do
        allow(service).to receive(:find_or_create_skill).and_return(skill_id)
        allow(schema_less_ticket).to receive(:text_tc04).and_return({})
        allow(schema_less_ticket).to receive(:update_columns).with(text_tc04: {})
      end

      it 'sets skill_id on ticket before attempting to save' do
        service.assign_skill_to_ticket(ticket)

        expect(ticket).to have_received(:skill_id=).with(skill_id)
        expect(schema_less_ticket).to have_received(:update_columns).with(text_tc04: {})
      end

      it 'creates the job_args hash with correct structure' do
        expected_job_args = {
          ticket_id: ticket.id,
          skill_id: skill_id
        }

        service.assign_skill_to_ticket(ticket)

        expect(SidekiqWorker).to have_received(:enqueue).with(
          Karafka::SkillCore::SkillMigrationWorker,
          expected_job_args
        )
      end
    end
  end
end
