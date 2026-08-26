# frozen_string_literal: true

require_relative '../../../../../spec/spec_helper'

RSpec.describe ::Ticket::TicketBlueprint, type: :unit do
  describe 'view :xla_condition_fields' do
    let(:requester) do
      double('Requester',
             vip_user: true,
             location_id: 24_176,
             department_ids: [14_756],
             requester_group_ids: %w[7432 7433])
    end

    let(:itil_ticket) { double('ItilTicket') }

    let(:ticket) do
      double('Ticket',
             id: 1, display_id: 10,
             status: 2, priority: 1, source: 1, urgency: 1, impact: 1,
             ticket_type: 'Incident',
             group_id: 40_671, responder_id: 25_023, requester_id: 25_024,
             department_id: 14_756, category: 'Hardware', sub_category: 'Laptop',
             item_category: 'ThinkPad', workspace_id: 2, email_config_id: nil,
             created_at: Time.zone.parse('2026-04-10T10:00:00Z'),
             updated_at: Time.zone.parse('2026-04-10T11:00:00Z'),
             requester: requester, itil_ticket: itil_ticket,
             requested_parent_catalog_item: 67_601,
             requested_parent_catalog_category: [14_738])
    end

    before do
      allow(itil_ticket).to receive(:read_attribute).with(:approval_status).and_return(0)
    end

    subject(:entity_hash) do
      described_class.render_as_hash(ticket, view: :xla_condition_fields)
    end

    it 'renders every declared scalar ticket field' do
      expect(entity_hash).to include(
        status: 2, priority: 1, source: 1, urgency: 1, impact: 1,
        ticket_type: 'Incident',
        group_id: 40_671, responder_id: 25_023, requester_id: 25_024,
        department_id: 14_756,
        category: 'Hardware', sub_category: 'Laptop', item_category: 'ThinkPad',
        workspace_id: 2, email_config_id: nil
      )
    end

    it 'includes timestamps (needed for time-window policy matching)' do
      expect(entity_hash).to include(:created_at, :updated_at)
    end

    it 'exposes approval_status via itil_ticket.read_attribute (avoids service_request? override)' do
      expect(entity_hash[:approval_status]).to eq(0)
      expect(itil_ticket).to have_received(:read_attribute).with(:approval_status)
    end

    it 'exposes catalog request fields (unconditional safe emit for non-service tickets)' do
      expect(entity_hash[:requested_parent_catalog_item]).to eq(67_601)
      expect(entity_hash[:requested_parent_catalog_category]).to eq([14_738])
    end

    describe 'requester-delegated fields' do
      it 'uses UNPREFIXED keys (vip_user, location_id, department_ids, requester_group_ids)' do
        # Crucial: these must match what IntelligentAssignment publishes and what
        # RuleEvaluator expects. Any prefix like "requester_vip_user" would
        # silently fail condition matching.
        expect(entity_hash).to include(
          vip_user: true,
          location_id: 24_176,
          department_ids: [14_756],
          requester_group_ids: %w[7432 7433]
        )
      end

      context 'when requester is nil (deleted user / pre-persist race)' do
        it 'emits nil safely instead of raising' do
          allow(ticket).to receive(:requester).and_return(nil)
          expect(entity_hash).to include(
            vip_user: nil, location_id: nil,
            department_ids: nil, requester_group_ids: nil
          )
        end
      end

      context 'when itil_ticket is nil (legacy ticket)' do
        it 'emits nil for approval_status and catalog fields' do
          allow(ticket).to receive(:itil_ticket).and_return(nil)
          allow(ticket).to receive(:requested_parent_catalog_item).and_return(nil)
          allow(ticket).to receive(:requested_parent_catalog_category).and_return(nil)
          expect(entity_hash[:approval_status]).to be_nil
          expect(entity_hash[:requested_parent_catalog_item]).to be_nil
          expect(entity_hash[:requested_parent_catalog_category]).to be_nil
        end
      end
    end

    it 'returns a plain Hash suitable for Va::HashBasedNestedConditionEvaluator' do
      expect(entity_hash).to be_a(Hash)
    end
  end
end
