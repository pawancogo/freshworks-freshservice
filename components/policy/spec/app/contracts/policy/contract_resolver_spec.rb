# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Policy::Contracts::ContractResolver, type: :model do
  describe '.resolve' do
    it 'returns RiskPolicyContract for [:change, :risk_policy]' do
      contract = described_class.resolve(:change, :risk_policy)
      expect(contract).to be_a(::Policy::Contracts::Change::RiskPolicyContract)
    end

    it 'returns XlaPolicyContract for [:ticket, :xla_policy]' do
      contract = described_class.resolve(:ticket, :xla_policy)
      expect(contract).to be_a(::Policy::Contracts::Ticket::XlaPolicyContract)
    end

    it 'raises UnknownPolicyType for unregistered key' do
      expect { described_class.resolve(:unknown, :missing) }.to raise_error(Policy::Contracts::UnknownPolicyType)
    end

    it 'accepts string arguments and converts to symbols' do
      contract = described_class.resolve('ticket', 'xla_policy')
      expect(contract).to be_a(::Policy::Contracts::Ticket::XlaPolicyContract)
    end
  end

  describe '.resolve_from_policy_type' do
    it 'resolves risk-policies slug' do
      contract = described_class.resolve_from_policy_type('risk-policies')
      expect(contract).to be_a(::Policy::Contracts::Change::RiskPolicyContract)
    end

    it 'resolves xla-policies slug' do
      contract = described_class.resolve_from_policy_type('xla-policies')
      expect(contract).to be_a(::Policy::Contracts::Ticket::XlaPolicyContract)
    end

    it 'raises UnknownPolicyType for unknown slug' do
      expect { described_class.resolve_from_policy_type('unknown-policies') }.to raise_error(Policy::Contracts::UnknownPolicyType)
    end
  end
end
