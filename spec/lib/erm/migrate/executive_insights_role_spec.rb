# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Erm::Migrate::ErExecutiveRole, type: :unit do
  describe '.post_execute!' do
    it 'adds executive_insights_role feature when flag is enabled and plan is enterprise' do
      Account.current.remove_features([:executive_insights_role])
      allow(Account.current).to receive(:er_executive_role?).and_return(true)
      allow(Account.current).to receive(:plan_name).and_return('enterprise')

      expect do
        described_class.post_execute!
      end.to change { Account.current.features.executive_insights_role? }.from(false).to(true)
    end

    it 'returns false when er_executive_role flag is disabled' do
      allow(Account.current).to receive(:er_executive_role?).and_return(false)
      expect(described_class.post_execute!).to be false
    end

    it 'returns false when account is not on enterprise plan' do
      allow(Account.current).to receive(:er_executive_role?).and_return(true)
      allow(Account.current).to receive(:plan_name).and_return('pro')
      expect(described_class.post_execute!).to be false
    end
  end

  describe '.post_rollback!' do
    before do
      Account.current.add_features([:executive_insights_role])
    end

    it 'removes executive_insights_role feature' do
      expect do
        described_class.post_rollback!
      end.to change { Account.current.features.executive_insights_role? }.from(true).to(false)
    end
  end
end
