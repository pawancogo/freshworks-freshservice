# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Billing::Handler::Addons::Esignature do

  context 'plan_update' do

    it 'when addon is added' do
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, 0, 0)
      described_class.call(addon: { id: "esignature", quantity: 1, unit_price: 200 }, subscription: @account.subscription, options: { operation: :addition })
      usage_detail = Metering::Helper.metering_method(:e_signature, :usage_detail)
      expect(usage_detail[:total_trans]).to eq(30)
      expect(usage_detail[:used_trans]).to eq(0)
    end

    it 'when addon is updated - packs added' do
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, 30, 0)
      described_class.call(addon: { id: "esignature", quantity: 2, unit_price: 200 }, subscription: @account.subscription, options: { operation: :updation })
      usage_detail = Metering::Helper.metering_method(:e_signature, :usage_detail)
      expect(usage_detail[:total_trans]).to eq(60)
    end

    it 'when addon is updated - packs reduced' do
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, 60, 0)
      described_class.call(addon: { id: "esignature", quantity: 1, unit_price: 200 }, subscription: @account.subscription, options: { operation: :updation })
      usage_detail = Metering::Helper.metering_method(:e_signature, :usage_detail)
      expect(usage_detail[:total_trans]).to eq(30)
    end

    it 'when addon is renewed' do
      allow_any_instance_of(Account).to receive(:addons_from_cache).and_return({ esignature: { id: 'esignature', quantity: 1, unit_price: 90 } })
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, 30, 0)
      described_class.call(addon: { id: "esignature", quantity: 1, unit_price: 200 }, subscription: @account.subscription, options: { operation: :renewed })
      usage_detail = Metering::Helper.metering_method(:e_signature, :usage_detail)
      expect(usage_detail[:total_trans]).to eq(30)
      expect(usage_detail[:used_trans]).to eq(0)
    end

    it 'when addon raise error' do
      allow(Metering::Helper).to receive(:metering_method).and_raise(StandardError)
      expect(Rails.logger).to receive(:error).with(/Error updating esign metering/).once
      described_class.call(addon: { id: "esignature", quantity: 2, unit_price: 200 }, subscription: @account.subscription, options: { operation: :removal })
    end
  end
end
