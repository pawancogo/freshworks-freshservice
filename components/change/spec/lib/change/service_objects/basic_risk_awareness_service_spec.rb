# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Change::ServiceObjects::BasicRiskAwarenessService, type: :unit do
  let(:workspace) { double('Workspace', display_id: 1) }
  let(:tickets_scope) { double('TicketsScope') }
  let(:problems_scope) { double('ProblemsScope') }
  let(:change) do
    double('Change',
           id: 1,
           workspace: workspace,
           account_id: 1,
           wf_blackout_window: false,
           approval_status: 0,
           tickets: tickets_scope,
           itil_problems: problems_scope)
  end

  subject(:service) { described_class.new(change) }

  before do
    allow(change).to receive(:maintenance_window_breached?).and_return(false)
    allow(Itil::Approval).to receive(:translate_status_by_key).with(0).and_return('Not Requested')
    allow(tickets_scope).to receive(:exists?).and_return(true)
    allow(problems_scope).to receive(:exists?).and_return(false)
  end

  describe '#compute_signals' do
    it 'includes only signals that satisfy their include_when policy' do
      signals = service.compute_signals
      signal_names = signals.map { |s| s[:name] }
      expect(signal_names).not_to include('approval_status')
      expect(signal_names).not_to include('wf_blackout_window')
      expect(signal_names).not_to include('maintenance_window_breached')
    end

    it 'builds each signal with required keys' do
      signals = service.compute_signals
      signals.each do |signal|
        expect(signal).to include(:name, :value, :operator, :field_type, :evaluate_on)
        expect(signal[:operator]).to eq('is')
        expect(signal[:evaluate_on]).to eq('change')
      end
    end

    context 'when all signals satisfy their include_when policies' do
      before do
        allow(change).to receive(:wf_blackout_window).and_return(true)
        allow(change).to receive(:maintenance_window_breached?).and_return(true)
        allow(change).to receive(:approval_status).and_return(4)
        allow(Itil::Approval).to receive(:translate_status_by_key).with(4).and_return('Not Requested')
        allow(tickets_scope).to receive(:exists?).and_return(false)
        allow(problems_scope).to receive(:exists?).and_return(false)
      end

      it 'includes all four signals' do
        signals = service.compute_signals
        signal_names = signals.map { |s| s[:name] }
        expect(signal_names).to contain_exactly(
          'wf_blackout_window',
          'maintenance_window_breached',
          'approval_status',
          'associated_to_incidents_or_problems'
        )
      end
    end

    context 'wf_blackout_window signal' do
      it 'is excluded when blackout window is not present' do
        signals = service.compute_signals
        expect(signals.none? { |s| s[:name] == 'wf_blackout_window' }).to be true
      end

      it 'is included when blackout window is present' do
        allow(change).to receive(:wf_blackout_window).and_return(true)

        signals = service.compute_signals
        signal = signals.find { |s| s[:name] == 'wf_blackout_window' }
        expect(signal[:value]).to eq(true)
        expect(signal[:field_type]).to eq('custom_dropdown')
      end
    end

    context 'maintenance_window_breached signal' do
      it 'is excluded when window is not breached' do
        signals = service.compute_signals
        expect(signals.none? { |s| s[:name] == 'maintenance_window_breached' }).to be true
      end

      it 'is included when window is breached' do
        allow(change).to receive(:maintenance_window_breached?).and_return(true)

        signals = service.compute_signals
        signal = signals.find { |s| s[:name] == 'maintenance_window_breached' }
        expect(signal[:value]).to eq(true)
        expect(signal[:field_type]).to eq('custom_dropdown')
      end
    end

    context 'approval_status signal' do
      context 'when status is Not Requested' do
        before do
          allow(change).to receive(:approval_status).and_return(4)
          allow(Itil::Approval).to receive(:translate_status_by_key).with(4).and_return('Not Requested')
        end

        it 'is included with translated name as value' do
          signals = service.compute_signals
          signal = signals.find { |s| s[:name] == 'approval_status' }

          expect(signal[:value]).to eq('Not Requested')
          expect(signal[:field_type]).to eq('default_approval_status')
        end
      end

      context 'when status is Rejected' do
        before do
          allow(change).to receive(:approval_status).and_return(2)
          allow(Itil::Approval).to receive(:translate_status_by_key).with(2).and_return('Rejected')
        end

        it 'is included' do
          signals = service.compute_signals
          expect(signals.any? { |s| s[:name] == 'approval_status' }).to be true
        end
      end

      context 'when status is Cancelled' do
        before do
          allow(change).to receive(:approval_status).and_return(3)
          allow(Itil::Approval).to receive(:translate_status_by_key).with(3).and_return('Cancelled')
        end

        it 'is included' do
          signals = service.compute_signals
          expect(signals.any? { |s| s[:name] == 'approval_status' }).to be true
        end
      end

      context 'when status is Requested' do
        it 'is excluded' do
          signals = service.compute_signals
          expect(signals.none? { |s| s[:name] == 'approval_status' }).to be true
        end
      end

      context 'when status is Approved' do
        before do
          allow(change).to receive(:approval_status).and_return(1)
          allow(Itil::Approval).to receive(:translate_status_by_key).with(1).and_return('Approved')
        end

        it 'is excluded' do
          signals = service.compute_signals
          expect(signals.none? { |s| s[:name] == 'approval_status' }).to be true
        end
      end
    end

    context 'associated_to_incidents_or_problems signal' do
      context 'when neither tickets nor problems exist' do
        before do
          allow(tickets_scope).to receive(:exists?).and_return(false)
          allow(problems_scope).to receive(:exists?).and_return(false)
        end

        it 'is included with false value' do
          signals = service.compute_signals
          signal = signals.find { |s| s[:name] == 'associated_to_incidents_or_problems' }
          expect(signal).to be_present
          expect(signal[:value]).to be false
          expect(signal[:field_type]).to eq('custom_dropdown')
        end
      end

      context 'when tickets exist' do
        before do
          allow(tickets_scope).to receive(:exists?).and_return(true)
          allow(problems_scope).to receive(:exists?).and_return(false)
        end

        it 'is excluded' do
          signals = service.compute_signals
          expect(signals.none? { |s| s[:name] == 'associated_to_incidents_or_problems' }).to be true
        end
      end

      context 'when problems exist' do
        before do
          allow(tickets_scope).to receive(:exists?).and_return(false)
          allow(problems_scope).to receive(:exists?).and_return(true)
        end

        it 'is excluded' do
          signals = service.compute_signals
          expect(signals.none? { |s| s[:name] == 'associated_to_incidents_or_problems' }).to be true
        end
      end

      context 'when both tickets and problems exist' do
        before do
          allow(tickets_scope).to receive(:exists?).and_return(true)
          allow(problems_scope).to receive(:exists?).and_return(true)
        end

        it 'is excluded' do
          signals = service.compute_signals
          expect(signals.none? { |s| s[:name] == 'associated_to_incidents_or_problems' }).to be true
        end
      end
    end
  end

  describe '#include_signal? (private, branch coverage)' do
    describe ':always condition' do
      it 'returns true regardless of a truthy value' do
        result = service.send(:include_signal?, :always, true)
        expect(result).to be true
      end

      it 'returns true regardless of a falsy value' do
        result = service.send(:include_signal?, :always, false)
        expect(result).to be true
      end

      it 'returns true regardless of a nil value' do
        result = service.send(:include_signal?, :always, nil)
        expect(result).to be true
      end
    end

    describe ':risk_awareness_approval condition' do
      it 'returns true when approval status is Not Requested' do
        allow(change).to receive(:approval_status).and_return(4)
        result = service.send(:include_signal?, :risk_awareness_approval, 'Not Requested')
        expect(result).to be true
      end

      it 'returns true when approval status is Rejected' do
        allow(change).to receive(:approval_status).and_return(2)
        result = service.send(:include_signal?, :risk_awareness_approval, 'Rejected')
        expect(result).to be true
      end

      it 'returns true when approval status is Cancelled' do
        allow(change).to receive(:approval_status).and_return(3)
        result = service.send(:include_signal?, :risk_awareness_approval, 'Cancelled')
        expect(result).to be true
      end

      it 'returns false when approval status is Requested' do
        result = service.send(:include_signal?, :risk_awareness_approval, 'Requested')
        expect(result).to be false
      end

      it 'returns false when approval status is Approved' do
        allow(change).to receive(:approval_status).and_return(1)
        result = service.send(:include_signal?, :risk_awareness_approval, 'Approved')
        expect(result).to be false
      end
    end

    describe 'unrecognized condition (else branch)' do
      it 'returns false for an unknown symbol condition' do
        result = service.send(:include_signal?, :unknown, true)
        expect(result).to be false
      end

      it 'returns false for a nil condition' do
        result = service.send(:include_signal?, nil, true)
        expect(result).to be false
      end

      it 'returns false for a string condition' do
        result = service.send(:include_signal?, 'always', true)
        expect(result).to be false
      end
    end
  end

  describe '#call' do
    let(:schema_less_record) { double('SchemaLessData') }
    let(:account) { double('Account', id: 42) }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(schema_less_record).to receive(:score_details=)
      allow(schema_less_record).to receive(:save!)
    end

    context 'when schema_less_data already exists' do
      before do
        allow(change).to receive(:schema_less_data).and_return(schema_less_record)
      end

      it 'persists signals as JSON to the existing record' do
        service.call

        expect(schema_less_record).to have_received(:score_details=) do |json|
          parsed = JSON.parse(json)
          expect(parsed).to have_key('basic_risk_awareness')
          expect(parsed['basic_risk_awareness']).to be_an(Array)
        end
        expect(schema_less_record).to have_received(:save!)
      end
    end

    context 'when schema_less_data does not exist' do
      before do
        allow(change).to receive(:schema_less_data).and_return(nil)
        allow(change).to receive(:build_schema_less_data).and_return(schema_less_record)
      end

      it 'builds a new record and persists signals' do
        service.call

        expect(change).to have_received(:build_schema_less_data).with(
          account_id: 42,
          workspace_id: 1,
          itil_type: 'Itil::Change'
        )
        expect(schema_less_record).to have_received(:save!)
      end
    end

    it 'persists only signals that satisfy their include_when policy' do
      allow(change).to receive(:schema_less_data).and_return(schema_less_record)
      allow(change).to receive(:approval_status).and_return(4)
      allow(Itil::Approval).to receive(:translate_status_by_key).with(4).and_return('Not Requested')

      service.call

      expect(schema_less_record).to have_received(:score_details=) do |json|
        parsed = JSON.parse(json)
        signals = parsed['basic_risk_awareness']
        signal_names = signals.map { |s| s['name'] }
        expect(signal_names).to include('approval_status')
      end
    end
  end
end
