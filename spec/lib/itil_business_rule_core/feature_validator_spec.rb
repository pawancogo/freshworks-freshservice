# frozen_string_literal: true

RSpec.describe ItilBusinessRuleCore::FeatureValidator, type: :service do
  describe '#validate' do
    let(:account) { double('Account') }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:business_rules_enabled?).and_return(true)
    end

    it 'returns true when business_rules_enabled? is true' do
      validator = described_class.new
      expect(validator.validate).to be true
    end

    it 'returns false when business_rules_enabled? is false' do
      allow(account).to receive(:business_rules_enabled?).and_return(false)
      validator = described_class.new
      expect(validator.validate).to be false
    end
  end

  describe '#module_specific_validation?' do
    it 'returns true by default' do
      validator = described_class.new
      expect(validator.send(:module_specific_validation?)).to be true
    end
  end
end
