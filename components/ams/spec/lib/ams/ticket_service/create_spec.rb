# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Ams::TicketService::Create do
  include WorkspaceHelper
  include TicketHelper
  include DateTimeFormatter
  include Ams::Ticket::TicketsTestHelper

  let(:alert_show) do
    alert_show_data
  end

  let(:workspace) { Account.current.workspaces.primary_workspace }

  let(:ticket_update_params) { {priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]} }

  let(:ticket_update_params_with_status) { {status: Ticket::TicketField::TicketStatus::RESOLVED} }

  let(:ticket_create_params_without_actual_description) { ticket_params_with_description_hash }

  before do
    User.first.make_current
  end

  describe '#call' do
    it 'will create incident' do
      count_before_create = Helpdesk::Ticket.count
      described_class.new(ticket_params_with_description_hash).call
      expect( Helpdesk::Ticket.count).to be_eql(count_before_create + 1)
    end

    it 'creates ticket with special char in subject' do
      subject = "Test subject with <, >, % and &"
      ticket_params = ticket_params_with_description_hash.tap do |hsh|
        hsh[:subject] = subject
      end
      expect(Helpdesk::HtmlSanitizer).not_to receive(:clean).with(subject)
      ticket = described_class.new(ticket_params).call
      expect( ticket.subject ).to be_eql(subject)
    end

    it 'creates ticket with responder belongs to group' do
      @group.agents = [User.current]
      ticket_params = ticket_params_with_description_hash.tap do |hsh|
        hsh[:responder_id] = User.current.id
      end
      ticket = described_class.new(ticket_params).call
      expect( ticket.responder_id ).to be_eql(User.current.id)
    end

    it 'creates ticket with urgency and impact' do
      allow_any_instance_of(Account).to receive(:urgency_impact_present?).and_return(true)
      ticket_params = ticket_params_with_description_hash.tap do |hsh|
        hsh[:urgency] = rand(1..3)
        hsh[:impact] = rand(1..3)
      end
      ticket = described_class.new(ticket_params).call
      expect( ticket.urgency ).not_to be_nil
      expect( ticket.impact ).not_to be_nil
    end

    it 'creates ticket with add note' do
      ticket_params = ticket_params_with_description_hash
      note_string = ticket_params[:notes]
      described_class.new(ticket_params).call
      expect(Account.current.notes.last.note_body.body_html).to be_eql(note_string)
    end

    it 'creates ticket with existing tags' do
      ticket_params = ticket_params_with_description_hash
      existing_tags = [Account.current.tags.new(name: ticket_params[:tags][0])]
      allow_any_instance_of(Workspace).to receive(:memoized_tags).and_return(existing_tags)
      ticket = described_class.new(ticket_params).call
      expect(ticket.tags.count).to be_eql(3)
    end

    it 'creates ticket with multiple notes' do
      note_array = ["Add note 1", "Add note 2"]
      ticket_params = ticket_params_with_description_hash.tap do |hsh|
        hsh[:notes] = note_array
      end
      described_class.new(ticket_params).call
      Account.current.notes.last(2).each_with_index do |note, index|
        expect(note.note_body.body_html).to be_eql(note_array[index])
      end
    end

    it 'creates ticket with note and does not spill ticket model changes in note create' do
      Account.current.features.workflow.create
      ticket_params_with_description_hash.tap do |hsh|
        hsh[:note] = "Add note"
      end
      allow(LoadBalancedSidekiqWorker).to receive(:enqueue).and_call_original
      expect(LoadBalancedSidekiqWorker).to receive(:enqueue).with(Workflow::ProcessExecution, hash_including(current_events: {incident: :create, ticket_action: :create}))
      expect(LoadBalancedSidekiqWorker).not_to receive(:enqueue).with(Workflow::ProcessExecution, hash_including(current_events: {incident: :update, ticket_action: :update}))
      described_class.new(ticket_params_with_description_hash).call
    end

    it 'creates ticket with construct_description' do
      ticket = described_class.new(ticket_create_params_without_actual_description).call
      desc = ticket_create_params_without_actual_description[:description]
      created_time = formated_date(Time.zone.parse(desc['created_time']).in_time_zone(Account.current.time_zone), { format: :short_day_with_month_and_time, include_year: true })
      tags_plain = desc['tags'].join(', ')
      expect(ticket.description).to include(created_time)
      expect(ticket.description).to include(tags_plain)
      %w[description integration_name node metric_name metric_value resource].each do |field|
        expect(ticket.description).to include(desc[field].to_s)
      end
    end

    it 'creates ticket with custom fields' do
      create_custom_text_field(options: { name: 'custom_text_field' })
      custom_text_value = Faker::Lorem.word
      ticket_params = ticket_params_with_description_hash.merge(
        custom_fields: { 'custom_text_field_1' => custom_text_value }
      )

      expect_any_instance_of(Ams::TicketService::CustomFieldsService).to receive(:call).and_call_original

      ticket = described_class.new(ticket_params).call

      expect(ticket.custom_field["custom_text_field_1"]).to eq(custom_text_value)
    end

    it 'creates ticket with workflow actions' do
      lookup_field = create_ticket_lookup_field(name: 'custom_lookup_field')
      agent_id = @account.agents.sample.id.to_s
      ticket_params = ticket_params_with_description_hash.merge(
        workflow_actions: {
          lookup_field.prefered_ff_col.to_sym => {
            name: lookup_field.prefered_ff_col,
            value: agent_id,
            setter: 'update_to_lf'
          }
        })

      expect_any_instance_of(Ams::TicketService::WorkflowActionsService).to receive(:call).and_call_original

      ticket = described_class.new(ticket_params).call

      expect(ticket.additional_data[lookup_field.prefered_ff_col].to_s).to eq(agent_id)
    end

    it 'creates ticket with custom fields and workflow actions' do
      create_custom_text_field(options: { name: 'custom_text_field' })
      lookup_field = create_ticket_lookup_field(name: 'custom_lookup_field')
      custom_text_value = Faker::Lorem.word
      agent_id = @account.agents.sample.id.to_s
      ticket_params = ticket_params_with_description_hash.merge(
        custom_fields: {
          'custom_text_field_1' => custom_text_value
        },
        workflow_actions: {
          lookup_field.prefered_ff_col.to_sym => {
            name: lookup_field.prefered_ff_col,
            value: agent_id,
            setter: 'update_to_lf'
          }
        }
      )

      expect_any_instance_of(Ams::TicketService::CustomFieldsService).to receive(:call).and_call_original
      expect_any_instance_of(Ams::TicketService::WorkflowActionsService).to receive(:call).and_call_original

      ticket = described_class.new(ticket_params).call

      expect(ticket.custom_field["custom_text_field_1"]).to eq(custom_text_value)
      expect(ticket.additional_data[lookup_field.prefered_ff_col].to_s).to eq(agent_id)
    end

    describe 'for creating major incident' do
      before(:each) do
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      end

      # `major_incident?` branch condition for (true, false, false)
      context 'with MI ticket_type passed AND major_incident feature false AND temp flag false' do
        it 'creates normal incident only' do
          @account.features.major_incident.destroy
          ticket = described_class.new(major_incident_ticket_params).call
          expect(ticket.ticket_type).to be_eql(TicketConstants::INCIDENT)
        end
      end

      # `major_incident?` branch condition for (false, true, false)
      context 'with MI ticket_type is not passed AND major_incident feature true AND temp flag false' do
        it 'creates normal incident only' do
          @account.features.major_incident.create
          ticket = described_class.new(ticket_params_with_description_hash).call
          expect(ticket.ticket_type).to be_eql(TicketConstants::INCIDENT)
        end
      end

      # `major_incident?` branch condition for (false, false, true)
      context 'with MI ticket_type is not passed AND major_incident feature false AND temp flag true' do
        it 'creates normal incident only' do
          @account.features.major_incident.destroy
          ticket = described_class.new(ticket_params_with_description_hash).call
          expect(ticket.ticket_type).to be_eql(TicketConstants::INCIDENT)
        end
      end

      # `major_incident?` branch condition for (true, true, true)
      context 'with MI ticket_type is passed AND major_incident feature true AND temp flag true' do
        it 'creates major incident' do
          @account.features.major_incident.create
          ticket = described_class.new(major_incident_ticket_params).call
          expect(ticket.ticket_type).to be_eql(TicketConstants::MAJOR_INCIDENT)
        end
      end
    end
  end
end
