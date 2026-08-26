# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Ams::TicketService::Update do
  include WorkspaceHelper
  include TicketHelper
  include DateTimeFormatter
  include Ams::Ticket::TicketsTestHelper

  let(:alert_show) do
    alert_show_data
  end

  let(:workspace) { Account.current.workspaces.primary_workspace }

  let(:ticket_update_params) { {priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]} }

  let(:ticket_update_params_with_assets) { {assets: {ids: [1, 2], hostname: Faker::Internet.domain_name}} }

  let(:ticket_create_params_without_actual_description) { ticket_params_with_description_hash }

  before do
    User.first.make_current
  end

  describe '#update' do
    it 'will update ticket with priority' do
      ticket = create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts])
      described_class.new(ticket_update_params, ticket, nil).call
      expect(ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent])
    end

    it 'will update ticket status' do
      ticket = create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts], priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent])
      params = ticket_update_params.tap { |hsh| hsh[:priority] = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low] }
      described_class.new(params, ticket, nil).call
      expect(ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent])
    end

    it 'calls TicketUpdateService with assets and does not update ticket priority/status' do
      ticket = create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts])
      ticket_status = ticket.status
      ticket_priority = ticket.priority
      described_class.new(ticket_update_params_with_assets, ticket, nil).call
      ticket.reload
      expect(ticket.status).to be_eql(ticket_status)
      expect(ticket.priority).to be_eql(ticket_priority)
    end

    it 'does not update ticket priority when update priority is less than current priority' do
      ticket = create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts])
      ticket_status = ticket.status
      ticket_priority = ticket.priority
      described_class.new(ticket_update_params_with_assets, ticket, nil).call
      ticket.reload
      expect(ticket.status).to be_eql(ticket_status)
      expect(ticket.priority).to be_eql(ticket_priority)
    end

    describe 'for alert_automator enabled account' do
      let(:new_ticket) { create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts]) }

      before do
        Account.current.enable_alert_automator!
      end

      it 'will update ticket' do
        ticket = new_ticket
        meta = workflow_meta([
          {
            'name' => 'priority',
            'values' => [TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent].to_s]
          }
        ])
        described_class.new(ticket_update_params, ticket, meta).call
        expect(ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent])
      end

      it 'updates ticket with responder belongs to group' do
        ticket = new_ticket
        @group.agents = [User.current]
        ticket_params = ticket_params_with_description_hash.tap do |hsh|
          hsh[:responder_id] = User.current.id
        end
        meta = workflow_meta([
          {
            'name' => 'responder_id',
            'values' => [User.current.id.to_s]
          }
        ])
        described_class.new(ticket_params, ticket, meta).call
        expect( ticket.reload.responder_id ).to be_eql(User.current.id)
      end

      it 'updates ticket with add note' do
        ticket = new_ticket
        ticket_params = ticket_params_with_description_hash
        note_string = ticket_params[:notes]
        meta = workflow_meta([
          {
            'name' => 'add_note',
            'dynamicBodyHtml' => note_string
          }
        ])
        described_class.new(ticket_params, ticket, meta).call
        expect(Account.current.notes.last.note_body.body_html).to be_eql(note_string)
      end

      it 'updates ticket with existing tags' do
        ticket = new_ticket
        ticket_params = ticket_params_with_description_hash
        existing_tags = [Account.current.tags.new(name: ticket_params[:tags][0])]
        meta = workflow_meta([
          {
            'name' => 'add_tag',
            'values' => [ticket_params[:tags][0].to_s]
          }
        ])
        allow_any_instance_of(Workspace).to receive(:memoized_tags).and_return(existing_tags)
        described_class.new(ticket_params, ticket, meta).call
        expect(ticket.reload.tags.count).to be_eql(3)
      end

      it 'updates ticket with new tags' do
        ticket = create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts])
        ticket_params = ticket_params_with_description_hash
        meta = workflow_meta([
          {
            'name' => 'add_tag',
            'values' => [ticket_params[:tags][0].to_s]
          },
          {
            'name' => 'add_tag',
            'values' => [ticket_params[:tags][1].to_s]
          },
          {
            'name' => 'add_tag',
            'values' => [ticket_params[:tags][2].to_s]
          }
        ])
        described_class.new(ticket_params, ticket, meta).call
        expect(ticket.reload.tags.count).to be_eql(3)
      end

      it 'updates ticket with multiple notes' do
        ticket = new_ticket
        note_array = ["Add note 1", "Add note 2"]
        ticket_params = ticket_params_with_description_hash.tap do |hsh|
          hsh[:notes] = note_array
        end
        meta = workflow_meta([
          {
            'name' => 'add_note',
            'dynamicBodyHtml' => note_array[0]
          },
          {
            'name' => 'add_note',
            'dynamicBodyHtml' => note_array[1]
          }
        ])
        described_class.new(ticket_params, ticket, meta).call
        Account.current.notes.last(2).each_with_index do |note, index|
          expect(note.note_body.body_html).to be_eql(note_array[index])
        end
      end

      it 'creates ticket with custom fields' do
        create_custom_text_field(options: { name: 'custom_text_field' })
        ticket = new_ticket
        custom_text_field_value = Faker::Lorem.word
        ticket_params = ticket_params_with_description_hash.tap do |hsh|
          hsh[:custom_fields] = {
            'custom_text_field_1' => custom_text_field_value
          }
        end
        meta = workflow_meta([
          {
            'name' => 'custom_text_field_1',
            'dynamicBodyHtml' => custom_text_field_value
          },
        ])
        described_class.new(ticket_params, ticket, meta).call
        ticket.reload
        expect( ticket.custom_field['custom_text_field_1'] ).not_to be_nil
      end

      describe '#filter_empty_tags_from_workflow_changes' do
        let(:service) { described_class.new({}, new_ticket, nil) }

        it 'filters out add_tag actions with empty string, whitespace values, empty array values' do
          changes = [
            { name: 'add_tag', values: [''], private: true },
            { name: 'add_tag', values: [], private: true },
            { name: 'add_tag', values: ['   ', "\t", "\n"], private: true },
            { name: 'status', values: ['6'] }
          ]

          filtered = service.send(:filter_empty_tags_from_workflow_changes, changes)

          expect(filtered.length).to eq(1)
          expect(filtered.first[:name]).to eq('status')
          expect(filtered.first[:values]).to eq(['6'])
        end

        it 'filters empty values from mixed array but keeps valid ones' do
          changes = [
            { name: 'add_tag', values: ['valid-tag-1', '   ', 'valid-tag-2'], private: true }
          ]

          filtered = service.send(:filter_empty_tags_from_workflow_changes, changes)

          expect(filtered.length).to eq(1)
          expect(filtered.first[:name]).to eq('add_tag')
          expect(filtered.first[:values]).to contain_exactly('valid-tag-1', 'valid-tag-2')
        end

        it 'handles multiple add_tag actions, filtering empty ones' do
          changes = [
            { name: 'add_tag', values: [''], private: true },
            { name: 'status', values: ['6'] },
            { name: 'add_tag', values: [], private: true },
            { name: 'add_tag', values: ['cpu-6'], private: true },
            { name: 'ticket_type', values: ['8'] }
          ]

          filtered = service.send(:filter_empty_tags_from_workflow_changes, changes)

          expect(filtered.length).to eq(3)
          expect(filtered.map { |c| c[:name] }).to contain_exactly('status', 'add_tag', 'ticket_type')

          add_tag_change = filtered.find { |c| c[:name] == 'add_tag' }
          expect(add_tag_change[:values]).to eq(['cpu-6'])
        end

        it 'preserves all non-add_tag workflow changes' do
          changes = [
            { name: 'priority', values: ['3'] },
            { name: 'add_tag', values: [''] },
            { name: 'status', values: ['6'] },
            { name: 'responder_id', values: ['123'] },
            { name: 'add_tag', values: ['valid-tag'] }
          ]

          filtered = service.send(:filter_empty_tags_from_workflow_changes, changes)

          expect(filtered.length).to eq(4)
          non_tag_changes = filtered.select { |c| c[:name] != 'add_tag' }
          expect(non_tag_changes.length).to eq(3)
          expect(non_tag_changes.map { |c| c[:name] }).to contain_exactly('priority', 'status', 'responder_id')
        end

        it 'handles nil changes gracefully' do
          filtered = service.send(:filter_empty_tags_from_workflow_changes, nil)

          expect(filtered).to be_nil
        end

        it 'handles non-array changes gracefully' do
          filtered = service.send(:filter_empty_tags_from_workflow_changes, 'not an array')

          expect(filtered).to eq('not an array')
        end
      end

      after do
        Account.current.clear_alert_automator!
      end
    end

    describe '#update_schema_less_ticket' do
      let(:ticket) { create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts]) }

      context 'when alerts_attached is true' do
        it 'updates alerts_info with attached as true' do
          params = { alerts_attached: true }
          described_class.new(params, ticket, nil).call
          ticket.reload
          expect(ticket.alerts_info).to eq({ attached: true })
        end
      end

      context 'when alerts_attached is false' do
        it 'updates alerts_info with attached as false' do
          params = { alerts_attached: false }
          described_class.new(params, ticket, nil).call
          ticket.reload
          expect(ticket.alerts_info).to eq({ attached: false })
        end
      end

      context 'when alerts_attached is not present in params' do
        it 'does not update alerts_info' do
          params = { priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
          expect(ticket.schema_less_ticket).not_to receive(:save)
          described_class.new(params, ticket, nil).call
        end
      end
    end
  end

  private

  def workflow_meta(changes)
    {
      workflow: {
        id: Faker::Number.number(digits: 3),
        name: Faker::Lorem.word ,
        workspace_id: Faker::Number.number(digits: 1),
        properties: {
          current_event_name: 'Alert is raised'
        },
        changes: changes
      }
    }
  end
end
