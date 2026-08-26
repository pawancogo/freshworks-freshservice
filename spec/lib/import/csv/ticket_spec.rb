# frozen_string_literal: true

require 'spec_helper'

describe Import::Csv::Ticket, type: :unit do
  include TicketHelper

  let(:account) { @account }
  let(:user) { account.users.first }
  let(:workspace_id) { Workspace.primary_workspace_display_id }

  let(:base_csv_row) do
    {
      ticket_id: '12345',
      requester_email: user.email,
      description: 'Test ticket description',
      subject: 'Test Subject',
      created_at: 1.day.ago.to_s,
      updated_at: Time.zone.now.to_s,
      status: 'Open'
    }
  end

  let(:model_field) do
    {
      ticket_id: :ticket_id,
      requester_email: :requester_email,
      description: :description,
      subject: :subject,
      created_at: :created_at,
      updated_at: :updated_at,
      status: :status,
      responder_email: :responder_email,
      resolved_at: :resolved_at,
      closed_at: :closed_at,
      pending_since: :pending_since,
      assigned_at: :assigned_at,
      first_assigned_at: :first_assigned_at
    }
  end

  let(:csv_ticket) do
    Import::Csv::Ticket.new(
      csv_row: base_csv_row,
      model_field: model_field,
      custom_field: {},
      admin_user_id: user.id,
      type_of_import: 'ticket',
      attachment_limit: nil,
      workspace_id: workspace_id
    )
  end

  before(:each) do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
  end

  describe '#ticket_states_attributes' do
    context 'when responder is present' do
      let(:responder) { account.users.find_by(helpdesk_agent: true) || create(:user, account: account, helpdesk_agent: true) }

      it 'sets assignment dates' do
        created_time = 2.days.ago
        updated_time = 1.day.ago

        csv_ticket.instance_variable_set(:@date_columns, {
          created_at: created_time,
          updated_at: updated_time
        })

        result = csv_ticket.send(:ticket_states_attributes, 2, responder)

        expect(result[:first_assigned_at]).to eq(created_time)
        expect(result[:assigned_at]).to eq(created_time)
      end

      it 'does not override existing assignment dates' do
        first_assigned = 3.days.ago
        assigned = 2.days.ago

        csv_ticket.instance_variable_set(:@date_columns, {
          created_at: 4.days.ago,
          updated_at: 1.day.ago,
          first_assigned_at: first_assigned,
          assigned_at: assigned
        })

        result = csv_ticket.send(:ticket_states_attributes, 2, responder)

        expect(result[:first_assigned_at]).to eq(first_assigned)
        expect(result[:assigned_at]).to eq(assigned)
      end
    end

    context 'when responder is nil' do
      it 'does not set assignment dates' do
        csv_ticket.instance_variable_set(:@date_columns, {
          created_at: 2.days.ago,
          updated_at: 1.day.ago
        })

        result = csv_ticket.send(:ticket_states_attributes, 2, nil)

        expect(result[:first_assigned_at]).to be_nil
        expect(result[:assigned_at]).to be_nil
      end
    end

    context 'when status is resolved (4)' do
      it 'sets resolved status dates' do
        updated_time = 1.hour.ago
        csv_ticket.instance_variable_set(:@date_columns, {
          created_at: 2.days.ago,
          updated_at: updated_time
        })

        result = csv_ticket.send(:ticket_states_attributes, 4, nil)

        expect(result[:resolved_at]).to eq(updated_time)
        expect(result[:status_updated_at]).to eq(updated_time)
      end

      it 'does not override existing resolved_at' do
        resolved_time = 2.hours.ago
        updated_time = 1.hour.ago

        csv_ticket.instance_variable_set(:@date_columns, {
          created_at: 2.days.ago,
          updated_at: updated_time,
          resolved_at: resolved_time
        })

        result = csv_ticket.send(:ticket_states_attributes, 4, nil)

        expect(result[:resolved_at]).to eq(resolved_time)
        expect(result[:status_updated_at]).to eq(resolved_time)
      end
    end

    context 'when status is closed (5)' do
      it 'sets closed status dates' do
        updated_time = 1.hour.ago
        csv_ticket.instance_variable_set(:@date_columns, {
          created_at: 2.days.ago,
          updated_at: updated_time
        })

        result = csv_ticket.send(:ticket_states_attributes, 5, nil)

        expect(result[:closed_at]).to eq(updated_time)
        expect(result[:resolved_at]).to eq(updated_time)
        expect(result[:status_updated_at]).to eq(updated_time)
      end

      it 'does not override existing closed_at and resolved_at' do
        closed_time = 3.hours.ago
        resolved_time = 2.hours.ago
        updated_time = 1.hour.ago

        csv_ticket.instance_variable_set(:@date_columns, {
          created_at: 2.days.ago,
          updated_at: updated_time,
          closed_at: closed_time,
          resolved_at: resolved_time
        })

        result = csv_ticket.send(:ticket_states_attributes, 5, nil)

        expect(result[:closed_at]).to eq(closed_time)
        expect(result[:resolved_at]).to eq(resolved_time)
        expect(result[:status_updated_at]).to eq(closed_time)
      end
    end

    context 'when status is pending (3)' do
      it 'sets pending status dates' do
        updated_time = 1.hour.ago
        csv_ticket.instance_variable_set(:@date_columns, {
          created_at: 2.days.ago,
          updated_at: updated_time
        })

        result = csv_ticket.send(:ticket_states_attributes, 3, nil)

        expect(result[:pending_since]).to eq(updated_time)
        expect(result[:status_updated_at]).to eq(updated_time)
        expect(result[:sla_timer_stopped_at]).to eq(updated_time)
      end

      it 'does not override existing pending_since' do
        pending_time = 2.hours.ago
        updated_time = 1.hour.ago

        csv_ticket.instance_variable_set(:@date_columns, {
          created_at: 2.days.ago,
          updated_at: updated_time,
          pending_since: pending_time
        })

        result = csv_ticket.send(:ticket_states_attributes, 3, nil)

        expect(result[:pending_since]).to eq(pending_time)
        expect(result[:status_updated_at]).to eq(pending_time)
        expect(result[:sla_timer_stopped_at]).to eq(pending_time)
      end
    end

    context 'when status is open or other (not 3, 4, or 5)' do
      it 'does not set status-specific dates' do
        updated_time = 1.hour.ago
        csv_ticket.instance_variable_set(:@date_columns, {
          created_at: 2.days.ago,
          updated_at: updated_time
        })

        result = csv_ticket.send(:ticket_states_attributes, 2, nil)

        expect(result[:resolved_at]).to be_nil
        expect(result[:closed_at]).to be_nil
        expect(result[:pending_since]).to be_nil
        expect(result[:status_updated_at]).to be_nil
      end
    end
  end

  describe '#set_assignment_dates' do
    it 'sets first_assigned_at to created_at when not present' do
      created_time = 2.days.ago

      csv_ticket.instance_variable_set(:@date_columns, {
        created_at: created_time
      })

      csv_ticket.send(:set_assignment_dates)
      date_columns = csv_ticket.instance_variable_get(:@date_columns)

      expect(date_columns[:first_assigned_at]).to eq(created_time)
    end

    it 'sets assigned_at to first_assigned_at when not present' do
      created_time = 2.days.ago

      csv_ticket.instance_variable_set(:@date_columns, {
        created_at: created_time
      })

      csv_ticket.send(:set_assignment_dates)
      date_columns = csv_ticket.instance_variable_get(:@date_columns)

      expect(date_columns[:assigned_at]).to eq(created_time)
    end

    it 'does not override existing first_assigned_at' do
      first_assigned = 3.days.ago
      csv_ticket.instance_variable_set(:@date_columns, {
        created_at: 2.days.ago,
        first_assigned_at: first_assigned
      })

      csv_ticket.send(:set_assignment_dates)
      date_columns = csv_ticket.instance_variable_get(:@date_columns)

      expect(date_columns[:first_assigned_at]).to eq(first_assigned)
    end
  end

  describe '#set_resolved_status_dates' do
    it 'sets resolved_at and status_updated_at' do
      updated_time = 1.hour.ago
      csv_ticket.instance_variable_set(:@date_columns, {
        updated_at: updated_time
      })

      csv_ticket.send(:set_resolved_status_dates)
      date_columns = csv_ticket.instance_variable_get(:@date_columns)

      expect(date_columns[:resolved_at]).to eq(updated_time)
      expect(date_columns[:status_updated_at]).to eq(updated_time)
    end
  end

  describe '#set_closed_status_dates' do
    it 'sets closed_at, resolved_at, and status_updated_at' do
      updated_time = 1.hour.ago
      csv_ticket.instance_variable_set(:@date_columns, {
        updated_at: updated_time
      })

      csv_ticket.send(:set_closed_status_dates)
      date_columns = csv_ticket.instance_variable_get(:@date_columns)

      expect(date_columns[:closed_at]).to eq(updated_time)
      expect(date_columns[:resolved_at]).to eq(updated_time)
      expect(date_columns[:status_updated_at]).to eq(updated_time)
    end
  end

  describe '#set_pending_status_dates' do
    it 'sets pending_since, status_updated_at, and sla_timer_stopped_at' do
      updated_time = 1.hour.ago
      csv_ticket.instance_variable_set(:@date_columns, {
        updated_at: updated_time
      })

      csv_ticket.send(:set_pending_status_dates)
      date_columns = csv_ticket.instance_variable_get(:@date_columns)

      expect(date_columns[:pending_since]).to eq(updated_time)
      expect(date_columns[:status_updated_at]).to eq(updated_time)
      expect(date_columns[:sla_timer_stopped_at]).to eq(updated_time)
    end
  end

  describe '#set_status_specific_dates' do
    it 'calls set_resolved_status_dates for status 4' do
      csv_ticket.instance_variable_set(:@date_columns, {
        updated_at: 1.hour.ago
      })

      expect(csv_ticket).to receive(:set_resolved_status_dates)
      csv_ticket.send(:set_status_specific_dates, 4)
    end

    it 'calls set_closed_status_dates for status 5' do
      csv_ticket.instance_variable_set(:@date_columns, {
        updated_at: 1.hour.ago
      })

      expect(csv_ticket).to receive(:set_closed_status_dates)
      csv_ticket.send(:set_status_specific_dates, 5)
    end

    it 'calls set_pending_status_dates for status 3' do
      csv_ticket.instance_variable_set(:@date_columns, {
        updated_at: 1.hour.ago
      })

      expect(csv_ticket).to receive(:set_pending_status_dates)
      csv_ticket.send(:set_status_specific_dates, 3)
    end

    it 'does not call any status-specific method for other statuses' do
      csv_ticket.instance_variable_set(:@date_columns, {
        updated_at: 1.hour.ago
      })

      expect(csv_ticket).not_to receive(:set_resolved_status_dates)
      expect(csv_ticket).not_to receive(:set_closed_status_dates)
      expect(csv_ticket).not_to receive(:set_pending_status_dates)
      csv_ticket.send(:set_status_specific_dates, 2)
    end
  end

  describe 'integration test for ticket_states_attributes' do
    let(:responder) { account.users.find_by(helpdesk_agent: true) || create(:user, account: account, helpdesk_agent: true) }

    it 'correctly sets all date columns for a resolved ticket with responder' do
      created_time = 3.days.ago
      updated_time = 1.day.ago
      resolved_time = 2.days.ago

      csv_ticket.instance_variable_set(:@date_columns, {
        created_at: created_time,
        updated_at: updated_time,
        resolved_at: resolved_time
      })

      result = csv_ticket.send(:ticket_states_attributes, 4, responder)

      # Assignment dates
      expect(result[:first_assigned_at]).to eq(created_time)
      expect(result[:assigned_at]).to eq(created_time)

      # Resolved status dates
      expect(result[:resolved_at]).to eq(resolved_time)
      expect(result[:status_updated_at]).to eq(resolved_time)
    end
  end

  describe '#restore_ticket_states' do
    context 'when existing_ticket is nil' do
      it 'returns early without setting id in date_columns' do
        csv_ticket.instance_variable_set(:@date_columns, {
          created_at: 2.days.ago,
          updated_at: 1.day.ago
        })

        csv_ticket.send(:restore_ticket_states, nil)
        date_columns = csv_ticket.instance_variable_get(:@date_columns)

        expect(date_columns[:id]).to be_nil
      end
    end

    context 'when existing_ticket is present' do
      it 'sets id from existing ticket_states' do
        existing_ticket = account.tickets.last
        ticket_states_id = existing_ticket.ticket_states.id

        csv_ticket.instance_variable_set(:@date_columns, {
          created_at: 2.days.ago,
          updated_at: 1.day.ago
        })

        csv_ticket.send(:restore_ticket_states, existing_ticket)
        date_columns = csv_ticket.instance_variable_get(:@date_columns)

        expect(date_columns[:id]).to eq(ticket_states_id)
      end

      it 'handles ticket with nil ticket_states gracefully' do
        existing_ticket = double('Ticket', ticket_states: nil)

        csv_ticket.instance_variable_set(:@date_columns, {
          created_at: 2.days.ago,
          updated_at: 1.day.ago
        })

        csv_ticket.send(:restore_ticket_states, existing_ticket)
        date_columns = csv_ticket.instance_variable_get(:@date_columns)

        expect(date_columns[:id]).to be_nil
      end
    end

    context 'when called from ticket_states_attributes with existing_ticket' do
      it 'includes ticket_states id in the returned attributes' do
        existing_ticket = account.tickets.last
        ticket_states_id = existing_ticket.ticket_states.id

        csv_ticket.instance_variable_set(:@date_columns, {
          created_at: 2.days.ago,
          updated_at: 1.day.ago
        })

        result = csv_ticket.send(:ticket_states_attributes, 2, nil, existing_ticket)

        expect(result[:id]).to eq(ticket_states_id)
      end
    end
  end
end
