# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Ams::TicketService::CustomFieldsService do
  include WorkspaceHelper
  include TicketHelper
  include Ticket::TicketFieldsSpecHelper
  include Ams::TicketHelper

  before(:each) do
    destroy_existing_custom_field
  end

  describe '#call' do
    context 'when field type is custom_text' do
      before do
        create_custom_field_ticket('custom_text_field', :text)
        clear_ws_ticket_field_cache(Workspace.primary_workspace)
      end

      it 'will assign to existing ticket' do
        ticket = create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts])
        ticket = described_class.new(ticket: ticket, custom_fields: { 'custom_text_field_1' => Faker::Lorem.word }, workspace_id: ticket.workspace_id).call
        ticket.save_ticket
        expect(ticket.custom_field['custom_text_field_1']).to be_present
      end

      it 'will assign to new ticket' do
        ticket = FactoryBot.build(:ticket, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts], workspace_id: Workspace.primary_workspace.display_id)
        ticket = described_class.new(ticket: ticket, custom_fields: { 'custom_text_field_1' => Faker::Lorem.word }, workspace_id: ticket.workspace_id).call
        ticket.save_ticket
        expect(ticket.custom_field['custom_text_field_1']).to be_present
      end
    end

    context 'when field type is custom_dropdown' do
      let(:create_dd_field) { create_dropdown_field({ field_alias: "custom_dropdown_field_#{@account.id}", choices: %w[choice1 choice2] }) }

      it 'will assign valid choice to ticket' do
        ticket_field = create_dd_field
        random_choice = ticket_field.picklist_values.sample
        ticket = create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts])
        ticket = described_class.new(ticket: ticket, custom_fields: { 'custom_dropdown_field_1' => random_choice.id }, workspace_id: ticket.workspace_id).call
        ticket.save_ticket
        expect(ticket.custom_field['custom_dropdown_field_1']).to eql(random_choice.value)
      end

      it 'will not assign invalid choice to ticket' do
        create_dd_field
        ticket = create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts])
        ticket = described_class.new(ticket: ticket, custom_fields: { 'custom_dropdown_field_1' => 'invalid' }, workspace_id: ticket.workspace_id).call
        ticket.save_ticket
        expect(ticket.custom_field['custom_dropdown_field_1']).to be_nil
      end
    end

    describe 'when field type is nested_field' do
      let(:custom_parent_field) { 'Australia' }
      let(:custom_child_field) { 'Queensland' }
      let(:custom_grand_child_field) { 'Brisbane' }
      let(:workspace_id) { Workspace.primary_workspace.display_id }

      before do
        create_nested_field_ticket({labels: %w(custom_parent custom_child custom_grandchild)})
        create_ticket_field_mapping(@account.id, { workspace_id: workspace_id })
        clear_ws_ticket_field_cache(Workspace.primary_workspace)
      end

      context 'with parent, child, grand_child field' do
        it 'will assign to ticket' do
          ticket = create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts])
          ticket = described_class.new(ticket: ticket, custom_fields: {
            'custom_parent_1' => custom_parent_field,
            'custom_child_1' => custom_child_field,
            'custom_grandchild_1' => custom_grand_child_field
          }, workspace_id: workspace_id).call
          ticket.save_ticket
          expect(ticket.custom_field['custom_parent_1']).to be_present
          expect(ticket.custom_field['custom_child_1']).to be_present
          expect(ticket.custom_field['custom_grandchild_1']).to be_present
        end
      end

      context 'with parent, child field and without grand_child field' do
        it 'will assign to ticket' do
          ticket = create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts])
          ticket = described_class.new(ticket: ticket, custom_fields: {
            'custom_parent_1' => custom_parent_field,
            'custom_child_1' => custom_child_field
          }, workspace_id: workspace_id).call
          ticket.save_ticket
          expect(ticket.custom_field['custom_parent_1']).to be_present
          expect(ticket.custom_field['custom_child_1']).to be_present
        end
      end

      context 'with child, grand_child field and without parent field' do
        it 'will assign to ticket' do
          ticket = create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts])
          ticket = described_class.new(ticket: ticket, custom_fields: {
            'custom_child_1' => custom_child_field,
            'custom_grandchild_1' => custom_grand_child_field
            }, workspace_id: workspace_id).call
          ticket.save_ticket
          expect(ticket.custom_field['custom_child_1']).to be_present
          expect(ticket.custom_field['custom_grandchild_1']).to be_present
        end
      end

      context 'with parent field only' do
        it 'will assign to ticket' do
          ticket = create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts])
          ticket = described_class.new(ticket: ticket, custom_fields: {
            'custom_parent_1' => custom_parent_field,
          }, workspace_id: workspace_id).call
          ticket.save_ticket
          expect(ticket.custom_field['custom_parent_1']).to be_present
        end
      end

      context 'with child field only' do
        it 'will assign to ticket' do
          ticket = create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts])
          ticket = described_class.new(ticket: ticket, custom_fields: {
            'custom_child_1' => custom_child_field
            }, workspace_id: workspace_id).call
          ticket.save_ticket
          expect(ticket.custom_field['custom_child_1']).to be_present
        end
      end

      context 'with grandchild field only' do
        it 'will assign to ticket' do
          ticket = create_ticket(source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts])
          ticket = described_class.new(ticket: ticket, custom_fields: {
            'custom_grandchild_1' => custom_grand_child_field
            }, workspace_id: workspace_id).call
          ticket.save_ticket
          expect(ticket.custom_field['custom_grandchild_1']).to be_present
        end
      end
    end
  end

  private

  def destroy_existing_custom_field
    @account.ticket_fields_with_nested_fields.custom_fields.each do |custom_field|
      custom_field.destroy
    end
    @account.clear_ticket_fields_from_cache
    @account.reload
  end
end
