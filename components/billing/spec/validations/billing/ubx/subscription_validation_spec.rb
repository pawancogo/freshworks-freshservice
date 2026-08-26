# frozen_string_literal: true

describe Billing::Ubx::SubscriptionValidation do
  describe 'Addons validations - Create' do
    let(:valid_addons) { { addons: [{ id: 'business_agents', quantity: Trial::Constants::ADDONS_ID_QUANTITY_MAPPING['business_agents'] }] } }
    let(:params) { {subscription: {plan_id: 'businessteam_pro_monthly' }} }

    it 'should return false for skip offline validation' do
      expect(described_class.new(params).send(:skip_offline_validation?)).to be_falsey
    end

    it 'should return true when esm enhancements flag enabled' do
      expect(described_class.new(params).send(:esm_enhancements_enabled?)).to be_truthy
    end

    it 'should return false when skip validation' do
      expect(described_class.new(params).send(:skip_validation?)).to be_falsey
    end

    it 'should return false when offline customer' do
      expect(described_class.new(params).send(:offline_customer?)).to be_falsey
    end
  end
end
