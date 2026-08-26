# frozen_string_literal: true

require_relative '../../../../../spec/spec_helper'

RSpec.describe ::Ticket::XlaPolicyConfig, type: :unit do
  subject(:config) { described_class }

  describe 'module-level constants and hooks' do
    it 'returns :ticket as module_type' do
      expect(config.module_type).to eq(:ticket)
    end

    it 'returns :xla_policy as policy_type' do
      expect(config.policy_type).to eq(:xla_policy)
    end

    it 'returns ::Ticket::TicketBlueprint as blueprint' do
      expect(config.blueprint).to eq(::Ticket::TicketBlueprint)
    end

    it 'returns :xla_condition_fields as blueprint_view' do
      expect(config.blueprint_view).to eq(:xla_condition_fields)
    end

    it 'returns ::Ticket::XlaEntityMetricsBuilder as entity_metrics_builder' do
      expect(config.entity_metrics_builder).to eq(::Ticket::XlaEntityMetricsBuilder)
    end
  end

  describe '.should_evaluate?' do
    let(:ticket) do
      double('Ticket',
             new_record?: false,
             flexifield: flexi,
             catalog_requested_item_added: false,
             itil_ticket: itil_ticket,
             xla_detail: xla_detail,
             cached_xla_policy_details: policy_details,
             safe_send: false)
    end
    let(:flexi) { double('Flexifield', changed?: false) }
    let(:itil_ticket) { double('ItilTicket', approval_status_changed?: false) }
    let(:xla_detail) { double('XlaDetail', xla_policy_id: 123) }
    let(:policy_details) { { active: true } }

    before do
      # Make the XLA_CONDITION_FIELDS "_changed?" safe_send calls all return false by default
      allow(ticket).to receive(:safe_send).and_return(false)
    end

    context 'when ticket is a new record' do
      it 'returns true' do
        allow(ticket).to receive(:new_record?).and_return(true)
        expect(config.should_evaluate?(ticket)).to be true
      end
    end

    context 'when a condition field changed' do
      it 'returns true for flexifield change' do
        allow(flexi).to receive(:changed?).and_return(true)
        expect(config.should_evaluate?(ticket)).to be true
      end

      it 'returns true for itil approval_status change' do
        allow(itil_ticket).to receive(:approval_status_changed?).and_return(true)
        expect(config.should_evaluate?(ticket)).to be true
      end

      it 'returns true for catalog item add' do
        allow(ticket).to receive(:catalog_requested_item_added).and_return(true)
        expect(config.should_evaluate?(ticket)).to be true
      end

      it 'returns true if any listed condition field changed' do
        allow(ticket).to receive(:safe_send).with('status_changed?').and_return(true)
        expect(config.should_evaluate?(ticket)).to be true
      end
    end

    context 'when no fields changed' do
      context 'and XLA policy binding is healthy' do
        it 'returns false' do
          expect(config.should_evaluate?(ticket)).to be_falsey
        end
      end

      context 'and xla_detail is missing' do
        it 'returns true (re-match needed)' do
          allow(ticket).to receive(:xla_detail).and_return(nil)
          expect(config.should_evaluate?(ticket)).to be true
        end
      end

      context 'and xla_policy_id is blank' do
        it 'returns true (re-match needed)' do
          allow(xla_detail).to receive(:xla_policy_id).and_return(nil)
          expect(config.should_evaluate?(ticket)).to be true
        end
      end

      context 'and cached policy details are blank' do
        it 'returns true (policy gone or invalid)' do
          allow(ticket).to receive(:cached_xla_policy_details).and_return({})
          expect(config.should_evaluate?(ticket)).to be true
        end
      end

      context 'and the bound policy is inactive' do
        it 'returns true (policy deactivated after binding)' do
          allow(ticket).to receive(:cached_xla_policy_details).and_return(active: false)
          expect(config.should_evaluate?(ticket)).to be true
        end
      end
    end
  end

  describe '.condition_fields_changed?' do
    let(:flexi) { double('Flexifield', changed?: false) }
    let(:itil) { double('ItilTicket', approval_status_changed?: false) }
    let(:ticket) do
      double('Ticket',
             flexifield: flexi,
             catalog_requested_item_added: false,
             itil_ticket: itil)
    end

    before { allow(ticket).to receive(:safe_send).and_return(false) }

    it 'returns false when nothing changed' do
      expect(config.condition_fields_changed?(ticket)).to be_falsey
    end

    it 'returns true when flexifield is marked changed' do
      allow(flexi).to receive(:changed?).and_return(true)
      expect(config.condition_fields_changed?(ticket)).to be true
    end

    it 'returns true when catalog_requested_item_added is set' do
      allow(ticket).to receive(:catalog_requested_item_added).and_return(true)
      expect(config.condition_fields_changed?(ticket)).to be true
    end

    it 'returns true when itil_ticket.approval_status changes' do
      allow(itil).to receive(:approval_status_changed?).and_return(true)
      expect(config.condition_fields_changed?(ticket)).to be true
    end

    it 'returns true for every listed condition field via _changed? safe_send' do
      described_class::XLA_CONDITION_FIELDS.each do |field|
        fresh = double('Ticket', flexifield: flexi, catalog_requested_item_added: false, itil_ticket: itil)
        allow(fresh).to receive(:safe_send).and_return(false)
        allow(fresh).to receive(:safe_send).with("#{field}_changed?").and_return(true)

        expect(config.condition_fields_changed?(fresh)).to(
          be(true),
          "expected '#{field}_changed?' to make condition_fields_changed? return true"
        )
      end
    end

    it 'uses safe-navigation on flexifield and itil_ticket (tolerates nils)' do
      safe_ticket = double('Ticket',
                           flexifield: nil,
                           catalog_requested_item_added: false,
                           itil_ticket: nil)
      allow(safe_ticket).to receive(:safe_send).and_return(false)

      expect { config.condition_fields_changed?(safe_ticket) }.not_to raise_error
    end
  end

  describe '.custom_fields_hash' do
    it 'delegates to ticket.custom_field_via_cache_for_api' do
      ticket = double('Ticket', custom_field_via_cache_for_api: { 'cf_number' => 10, 'cf_lookup' => 99 })
      expect(config.custom_fields_hash(ticket)).to eq('cf_number' => 10, 'cf_lookup' => 99)
    end

    it 'returns empty hash when cache returns nil' do
      ticket = double('Ticket', custom_field_via_cache_for_api: nil)
      expect(config.custom_fields_hash(ticket)).to eq({})
    end
  end

  describe '.should_compute_score?' do
    let(:ticket) do
      double('Ticket',
             xla_detail: double('XlaDetail', xla_policy_id: 123),
             is_resolved_or_closed?: false,
             resolved_now?: false)
    end

    it 'returns false if no xla_detail is attached' do
      allow(ticket).to receive(:xla_detail).and_return(nil)
      expect(config.should_compute_score?(ticket)).to be false
    end

    it 'returns false if xla_policy_id is nil (blank?)' do
      allow(ticket.xla_detail).to receive(:xla_policy_id).and_return(nil)
      expect(config.should_compute_score?(ticket)).to be false
    end

    it 'returns false if xla_policy_id is a blank string' do
      allow(ticket.xla_detail).to receive(:xla_policy_id).and_return('')
      expect(config.should_compute_score?(ticket)).to be false
    end

    it 'returns true for an active ticket without calling instance_variable_get or resolved_now?' do
      expect(ticket).not_to receive(:instance_variable_get)
      expect(ticket).not_to receive(:resolved_now?)
      expect(config.should_compute_score?(ticket)).to be true
    end

    it 'returns true when resolved/closed, @model_changes present, and resolved_now? is true' do
      allow(ticket).to receive(:is_resolved_or_closed?).and_return(true)
      allow(ticket).to receive(:instance_variable_get).with(:@model_changes).and_return({ status: [2, 5] })
      allow(ticket).to receive(:resolved_now?).and_return(true)
      expect(config.should_compute_score?(ticket)).to be true
    end

    it 'returns false when resolved/closed, @model_changes present, and resolved_now? is false' do
      allow(ticket).to receive(:is_resolved_or_closed?).and_return(true)
      allow(ticket).to receive(:instance_variable_get).with(:@model_changes).and_return({ status: [5, 6] })
      allow(ticket).to receive(:resolved_now?).and_return(false)
      expect(config.should_compute_score?(ticket)).to be false
    end

    it 'returns false when resolved/closed and @model_changes is nil without calling resolved_now?' do
      ticket = double('Ticket',
                      xla_detail: double('XlaDetail', xla_policy_id: 123),
                      is_resolved_or_closed?: true)
      allow(ticket).to receive(:instance_variable_get).with(:@model_changes).and_return(nil)
      expect(ticket).not_to receive(:resolved_now?)
      expect(config.should_compute_score?(ticket)).to be(false)
    end

    it 'returns false when resolved/closed and @model_changes is {} without calling resolved_now?' do
      ticket = double('Ticket',
                      xla_detail: double('XlaDetail', xla_policy_id: 123),
                      is_resolved_or_closed?: true)
      allow(ticket).to receive(:instance_variable_get).with(:@model_changes).and_return({})
      expect(ticket).not_to receive(:resolved_now?)
      expect(config.should_compute_score?(ticket)).to be(false)
    end
  end

  describe '.xla_ticket_resolved_transition_this_save? (private)' do
    let(:ticket) { double('Ticket') }

    it 'returns false when @model_changes is nil without calling resolved_now?' do
      allow(ticket).to receive(:instance_variable_get).with(:@model_changes).and_return(nil)
      expect(ticket).not_to receive(:resolved_now?)
      expect(config.send(:xla_ticket_resolved_transition_this_save?, ticket)).to be(false)
    end

    it 'returns false when @model_changes is {} without calling resolved_now?' do
      allow(ticket).to receive(:instance_variable_get).with(:@model_changes).and_return({})
      expect(ticket).not_to receive(:resolved_now?)
      expect(config.send(:xla_ticket_resolved_transition_this_save?, ticket)).to be(false)
    end

    it 'returns resolved_now? when @model_changes is non-blank' do
      allow(ticket).to receive(:instance_variable_get).with(:@model_changes).and_return({ status: [1, 2] })
      allow(ticket).to receive(:resolved_now?).and_return(true)
      expect(config.send(:xla_ticket_resolved_transition_this_save?, ticket)).to be(true)
    end

    it 'returns false when @model_changes present but resolved_now? is false' do
      allow(ticket).to receive(:instance_variable_get).with(:@model_changes).and_return({ status: [1, 2] })
      allow(ticket).to receive(:resolved_now?).and_return(false)
      expect(config.send(:xla_ticket_resolved_transition_this_save?, ticket)).to be(false)
    end
  end

  describe '.should_compute_score? from a live-read context (no save transaction)' do
    # Outside save, `@model_changes` is unset; we must not call `resolved_now?` (it assumes that hash).
    it 'returns true for an active ticket without touching model_changes or resolved_now?' do
      ticket = double('Ticket',
                      xla_detail: double('XlaDetail', xla_policy_id: 123),
                      is_resolved_or_closed?: false,
                      resolved_now?: false)
      expect(ticket).not_to receive(:instance_variable_get)
      expect(ticket).not_to receive(:resolved_now?)
      expect(config.should_compute_score?(ticket)).to be true
    end

    it 'returns false for a resolved ticket when @model_changes is absent without calling resolved_now?' do
      ticket = double('Ticket',
                      xla_detail: double('XlaDetail', xla_policy_id: 123),
                      is_resolved_or_closed?: true,
                      resolved_now?: false)
      allow(ticket).to receive(:instance_variable_get).with(:@model_changes).and_return(nil)
      expect(ticket).not_to receive(:resolved_now?)
      expect(config.should_compute_score?(ticket)).to be false
    end
  end
end
