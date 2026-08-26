# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Billing::Handler::Addons::IntegrationCenter do

  context 'plan_update' do
    it 'should update the plan for workato' do
      allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return(nil))
      expect_any_instance_of(Workato::Client).to receive(:plan_update).at_least(:once)
      described_class.call(addon: {id: "connector_app_tasks", quantity: 1, unit_price: 200}, subscription: @account.subscription, options: {operation: :removal})
    end

    it 'should log exception for plan update' do
      allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return(nil))
      allow_any_instance_of(Workato::Client).to receive(:plan_update).and_raise(StandardError)
      expect(Rails.logger).to receive(:error).with(/Error calling Workato plan_update/).once
      described_class.call(addon: {id: "connector_app_tasks", quantity: 2, unit_price: 200}, subscription: @account.subscription, options: {operation: :removal})
    end

    it 'should not call plan_update if operation type is renewed' do
      expect_any_instance_of(Workato::Client).to_not receive(:plan_update)
      described_class.call(addon: {id: "connector_app_tasks", quantity: 1, unit_price: 200}, subscription: @account.subscription, options: {operation: :renewed})
    end
  end
end
