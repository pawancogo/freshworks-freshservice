# frozen_string_literal: true

require 'spec_helper'

RSpec.describe SubscriptionPlan, type: :model do
  describe '.product_display_name' do
    it 'returns the correct product display name for esm cloud plans' do
      plan_id = SubscriptionPlan::ESM_CLOUD_PLAN_IDS.first
      expect(SubscriptionPlan.product_display_name(plan_id)).to eq(SubscriptionPlan::PRODUCT_DISPLAY_NAMES_BY_CLOUD[:esm])
    end

    it 'returns the correct product display name for msp plans' do
      plan_id = SubscriptionPlan::MSP_PLAN_IDS.first
      expect(SubscriptionPlan.product_display_name(plan_id)).to eq(SubscriptionPlan::PRODUCT_DISPLAY_NAMES_BY_CLOUD[:msp])
    end

    it 'returns the correct product display name for itsm plans' do
      plan_id = (SubscriptionPlan::ITSM_PLAN_IDS - SubscriptionPlan::ESM_CLOUD_PLAN_IDS).first
      expect(SubscriptionPlan.product_display_name(plan_id)).to eq(SubscriptionPlan::PRODUCT_DISPLAY_NAMES_BY_CLOUD[:itsm])
    end

    it 'returns nil for unknown plan ids' do
      invalid_plan_id = 1001
      expect(SubscriptionPlan.product_display_name(invalid_plan_id)).to be_nil
    end
  end

  describe '.display_name_with_product' do
    it 'returns the formatted display name with product for a given plan id' do
      plan_id = SubscriptionPlan::SUBSCRIPTION_PLAN_NAME_BY_ID.keys.first
      plan_name = SubscriptionPlan::SUBSCRIPTION_PLAN_NAME_BY_ID[plan_id]
      product_name = SubscriptionPlan.product_display_name(plan_id)
      expect(SubscriptionPlan.display_name_with_product(plan_id)).to eq("#{product_name} #{plan_name}")
    end
  end

  describe '.formatted_plan_display_name' do
    it 'returns the display name with product for esm cloud plans' do
      plan_id = SubscriptionPlan::ESM_CLOUD_PLAN_IDS.first
      expect(SubscriptionPlan.formatted_plan_display_name(plan_id)).to eq(SubscriptionPlan.display_name_with_product(plan_id))
    end

    it 'returns the plan display name for non-esm cloud plans' do
      plan_id = (SubscriptionPlan::SUBSCRIPTION_PLAN_NAME_BY_ID.keys - SubscriptionPlan::ESM_CLOUD_PLAN_IDS).first
      expect(SubscriptionPlan.formatted_plan_display_name(plan_id)).to eq(SubscriptionPlan::SUBSCRIPTION_PLAN_NAME_BY_ID[plan_id])
    end
  end
end
