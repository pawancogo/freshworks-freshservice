# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Escalation::Xla::TicketXlaEscalation, type: :unit do
  before do
    allow(Kernel).to receive(:debugger)
    allow(Account).to receive(:current).and_return(instance_double(Account, id: 7))
  end

  describe '#scoper' do
    it 'scopes tickets' do
      expect(described_class.allocate.scoper).to eq(Helpdesk::Ticket)
    end
  end

  describe '#module_type / #policy_type' do
    it 'match Ticket::XlaPolicyConfig for PolicyFetcherService' do
      inst = described_class.allocate
      expect(inst.module_type).to eq(Ticket::XlaPolicyConfig.module_type)
      expect(inst.policy_type).to eq(Ticket::XlaPolicyConfig.policy_type)
    end
  end

  describe '#initialize' do
    it 'loads entity via scoper using Account.current.id' do
      ticket = instance_double(Helpdesk::Ticket)
      expect(Helpdesk::Ticket).to receive(:find_by).with(id: 15, account_id: 7).and_return(ticket)
      inst = described_class.new(entity_id: 15)
      expect(inst.entity).to eq(ticket)
    end
  end

  describe '#load_escalation_context!' do
    let(:inst) { described_class.new(entity_id: 1) }

    before do
      allow(Helpdesk::Ticket).to receive(:find_by).with(id: 1, account_id: 7).and_return(ticket)
      allow(Itil::EmailNotification).to receive(:find_by).and_return(nil)
    end

    context 'without entity' do
      let(:ticket) { nil }

      it 'leaves policy and scores unset' do
        inst.send(:load_escalation_context!)
        expect(inst.instance_variable_get(:@policy)).to be_nil
        expect(inst.instance_variable_get(:@escalation_config)).to be_nil
        expect(inst.instance_variable_get(:@xla_score)).to be_nil
        expect(inst.instance_variable_get(:@email_notification)).to be_nil
      end
    end

    context 'with entity but no xla_detail' do
      let(:ticket) { instance_double(Helpdesk::Ticket, present?: true, workspace_id: 3, xla_detail: nil) }

      it 'returns before PolicyFetcherService when xla_detail is blank' do
        expect(Policy::Public::PolicyFetcherService).not_to receive(:new)

        inst.send(:load_escalation_context!)

        expect(inst.policy).to be_nil
        expect(inst.instance_variable_get(:@escalation_config)).to be_nil
      end
    end

    context 'with xla_detail but no policy id' do
      let(:xla_detail) { instance_double('XlaDetail', present?: true, xla_policy_id: nil, xla_score: nil, xla_escalation_level: nil) }
      let(:ticket) { instance_double(Helpdesk::Ticket, present?: true, workspace_id: 3, xla_detail: xla_detail) }

      it 'calls PolicyFetcherService with nil policy_id and assigns policy from fetcher' do
        fetcher = instance_double(Policy::Public::PolicyFetcherService, call: {})
        expect(Policy::Public::PolicyFetcherService).to receive(:new).with(
          policy_id: nil,
          module_type: Ticket::XlaPolicyConfig.module_type,
          policy_type: Ticket::XlaPolicyConfig.policy_type
        ).and_return(fetcher)

        inst.send(:load_escalation_context!)

        expect(inst.policy).to eq({})
        expect(inst.instance_variable_get(:@escalation_config)).to be_nil
      end
    end

    context 'with policy and escalations' do
      let(:escalations) { { '1' => { 'score' => 70, 'agents_id' => [1] } } }
      let(:policy_payload) { { id: 99, escalations: escalations } }
      let(:xla_detail) do
        instance_double(
          'XlaDetail',
          present?: true,
          xla_policy_id: 99,
          xla_score: 55.0,
          xla_escalation_level: 0
        )
      end
      let(:ticket) { instance_double(Helpdesk::Ticket, present?: true, workspace_id: 11, xla_detail: xla_detail) }
      let(:fetcher) { instance_double(Policy::Public::PolicyFetcherService, call: policy_payload) }

      before do
        allow(Policy::Public::PolicyFetcherService).to receive(:new).with(
          policy_id: 99,
          module_type: Ticket::XlaPolicyConfig.module_type,
          policy_type: Ticket::XlaPolicyConfig.policy_type
        ).and_return(fetcher)
      end

      it 'loads policy payload from PolicyFetcherService, normalized config, scores, and email notification' do
        notif = instance_double(Itil::EmailNotification)
        allow(Itil::EmailNotification).to receive(:find_by).and_return(notif)

        inst.send(:load_escalation_context!)

        expect(inst.policy).to eq(policy_payload)
        expect(inst.instance_variable_get(:@escalation_config)).to eq('1' => { 'score' => 70, 'agents_id' => [1] })
        expect(inst.instance_variable_get(:@xla_score)).to eq(55.0)
        expect(inst.instance_variable_get(:@current_escalation_level)).to eq(0)
        expect(inst.instance_variable_get(:@email_notification)).to eq(notif)
      end

      it 'assigns empty escalation_config when policy payload has blank escalations' do
        allow(fetcher).to receive(:call).and_return({ id: 99, escalations: {} })
        allow(Itil::EmailNotification).to receive(:find_by).and_return(nil)

        inst.send(:load_escalation_context!)

        expect(inst.instance_variable_get(:@escalation_config)).to eq({})
      end
    end
  end

  describe '#persist_escalation_state' do
    before do
      allow(Helpdesk::Ticket).to receive(:find_by).with(id: 1, account_id: 7).and_return(ticket)
    end

    let(:inst) { described_class.new(entity_id: 1) }

    context 'when xla_detail is present' do
      let(:detail) { instance_double(XlaDetail) }
      let(:ticket) { instance_double(Helpdesk::Ticket, xla_detail: detail) }

      it 'updates xla_detail columns' do
        expect(detail).to receive(:update_columns).with(xla_escalation_level: 3, xla_escalated: 1)
        inst.send(:persist_escalation_state, 3)
      end
    end
  end
end
