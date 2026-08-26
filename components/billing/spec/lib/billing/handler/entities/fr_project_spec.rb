# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Billing::Handler::Entities::FrProject do

  context 'Feature not present' do
    it 'Should return empty values if the subscription is non fr project plan' do
      allow_any_instance_of(Subscription).to receive(:fr_project_plan?).and_return(false)
      params = ubx_subscription_object[:subscription]
      response = Billing::Handler::Entities::FrProject.new(params: params).perform
      assert_equal response, fr_entity_response
    end

    it 'Should return empty values if the subscription is non fr project plan' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:fr_project).and_return(false)
      params = ubx_subscription_object[:subscription]
      response = Billing::Handler::Entities::FrProject.new(params: params).perform
      assert_equal response, fr_entity_response
    end
  end

  context 'Without Addon in CB' do
    it 'Should return empty values if db count == 0' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:fr_project).and_return(true)
      allow_any_instance_of(Billing::Handler::Entities::FrProject).to receive(:db_requester_pm_licenses).and_return(0)
      params = ubx_subscription_object[:subscription]
      response = Billing::Handler::Entities::FrProject.new(params: params).perform
      assert_equal response, fr_entity_response
    end

    it 'Should return fr_project_pack if the subscription if the db count > 0' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:fr_project).and_return(true)
      allow_any_instance_of(Billing::Handler::Entities::FrProject).to receive(:db_requester_pm_licenses).and_return(10)
      params = ubx_subscription_object[:subscription]
      response = Billing::Handler::Entities::FrProject.new(params: params).perform
      assert_equal response, fr_entity_response.merge({result: [{id: "fr_project", quantity: 10}], resync: true})
    end
  end

  context 'With Addon in CB' do
    it 'Should return configured addon if db count < subscribed count' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:fr_project).and_return(true)
      allow_any_instance_of(Billing::Handler::Entities::FrProject).to receive(:db_requester_pm_licenses).and_return(2)
      addon = {id: "fr_project", quantity: 10, unit_price: 200}
      params = ubx_subscription_object({addons: [addon]})[:subscription]
      response = Billing::Handler::Entities::FrProject.new(params: params, existing_addons: [addon].deep_dup).perform
      assert_equal response, fr_entity_response.merge({result: [addon]})
    end

    it 'Should return fr_project_pack with unit price if the subscription if the db count > subscribed account' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:fr_project).and_return(true)
      allow_any_instance_of(Billing::Handler::Entities::FrProject).to receive(:db_requester_pm_licenses).and_return(10)
      addon = {id: "fr_project", quantity: 2,  unit_price: 200}
      params = ubx_subscription_object({addons: [addon]})[:subscription]
      response = Billing::Handler::Entities::FrProject.new(params: params, existing_addons: [addon].deep_dup).perform
      assert_equal response, fr_entity_response.merge({result: [{id: "fr_project", quantity: 10, unit_price: 200}], resync: true})
    end

    it 'Should return fr_project_pack without unit price if the subscription if the db count > subscribed account' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:fr_project).and_return(true)
      allow_any_instance_of(Billing::Handler::Entities::FrProject).to receive(:db_requester_pm_licenses).and_return(10)
      addon = {id: "fr_project", quantity: 2}
      params = ubx_subscription_object({addons: [addon]})[:subscription]
      response = Billing::Handler::Entities::FrProject.new(params: params, existing_addons: [addon].deep_dup).perform
      assert_equal response, fr_entity_response.merge({result: [{id: "fr_project", quantity: 10}], resync: true})
    end
  end

  context 'downgrade?' do
    it 'should return false if plan is not fr_project_plan?' do
      allow_any_instance_of(Subscription).to receive(:fr_project_plan?).and_return(false)
      expect(described_class.downgrade?({}, @account.subscription)).to eq(false)
    end

    it 'should return true if new subscription licenses count is lesser than existing subscription' do
      allow_any_instance_of(Subscription).to receive(:fr_project_plan?).and_return(true)
      allow_any_instance_of(Subscription).to receive(:requester_pm_total_licenses).and_return(1000)
      expect(described_class.downgrade?({requester_pm_total_licenses: 900}, @account.subscription)).to eq(true)
    end

    it 'should return false if new subscription licenses count is greater than existing subscription' do
      allow_any_instance_of(Subscription).to receive(:fr_project_plan?).and_return(true)
      allow_any_instance_of(Subscription).to receive(:requester_pm_total_licenses).and_return(900)
      expect(described_class.downgrade?({requester_pm_total_licenses: 1000}, @account.subscription)).to eq(false)
    end
  end
end
