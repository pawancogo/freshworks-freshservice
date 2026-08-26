# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Escalation::EscalationTriggerResolver, type: :unit do
  describe '.resolve' do
    it 'resolves ticket + xla_policy pair' do
      klass = described_class.resolve(:ticket, :xla_policy)
      expect(klass).to eq(Escalation::Xla::TicketXlaEscalation)
    end

    it 'returns nil when module_type is blank' do
      expect(described_class.resolve(nil, described_class::POLICY_TYPE_XLA)).to be_nil
    end

    it 'returns nil when policy_type is blank' do
      expect(described_class.resolve(described_class::MODULE_TYPE_TICKET, nil)).to be_nil
    end

    it 'returns nil when the job pair is not registered' do
      expect(described_class.resolve(:ticket, :sla)).to be_nil
      expect(described_class.resolve(:change, :xla_policy)).to be_nil
    end
  end
end
