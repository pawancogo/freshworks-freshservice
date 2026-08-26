# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Billing::Handler::Entities::Asset do

  context 'Feature not present' do
    it 'Should return empty values if the subscription is non asset plan' do
      allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:non_asset_plan?).and_return(:false)
      response = Billing::Handler::Entities::Asset.new(params: ubx_subscription_object[:subscription], existing_addons: ubx_subscription_object[:subscription][:addons] || []).perform
      assert_equal response, asset_entity_response
    end
  end

  context 'Without Addon Input params from CB' do
    it 'Should return empty values  if db count is less than free assets if db assets < 100' do
      allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:db_assets).and_return(rand(1..100))
      response = Billing::Handler::Entities::Asset.new(params: ubx_subscription_object[:subscription], existing_addons: ubx_subscription_object[:subscription][:addons] || []).perform
      assert_equal response, asset_entity_response
    end

    it 'Should render required number of asset pack with resync true if db assets > 100' do
      allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:db_assets).and_return(rand(200..500))
      response = Billing::Handler::Entities::Asset.new(params: ubx_subscription_object[:subscription], existing_addons: ubx_subscription_object[:subscription][:addons] || []).perform
      assert_equal response, asset_entity_response.merge({result: [{id: "500_packet_v3", quantity: 1}], resync: true, asset_size: 500})
    end

    it 'Should render Unlimited Asset packs with resync true if db assets > 20000' do
      allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:db_assets).and_return(rand(20101..20200))
      response = Billing::Handler::Entities::Asset.new(params: ubx_subscription_object[:subscription], existing_addons: ubx_subscription_object[:subscription][:addons] || []).perform
      assert_equal response, asset_entity_response.merge({result: [{id: "unlimited_packet_v3", quantity: 1}], resync: true, asset_size: nil})
    end
  end

  context 'With Addon input params from CB TC-61804446' do

    it 'Should render empty response if db assets < 100' do
      allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:db_assets).and_return(rand(1..100))
      params = ubx_subscription_object({addons: [{id: 'test_addon', quantity: 1}]})
      response = Billing::Handler::Entities::Asset.new(params: params[:subscription], existing_addons: params[:subscription][:addons]).perform
      assert_equal response, asset_entity_response
    end

    it 'Should render  500_pack 1 if db assets > 100' do
      allow_any_instance_of(Subscription).to receive(:total_assets).and_return(rand(200..500))
      params = ubx_subscription_object({addons: [{id: 'test_addon', quantity: 1}]})
      response = Billing::Handler::Entities::Asset.new(params: params[:subscription], existing_addons: params[:subscription][:addons]).perform
      assert_equal response, asset_entity_response.merge({result: [{id: "500_packet_v3", quantity: 1}], resync: true, asset_size: 500})
    end

    it 'Should render unlimited asset pack if db assets > 20000' do
      allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:db_assets).and_return(rand(20101..20200))
      params = ubx_subscription_object({addons: [{id: 'test_addon', quantity: 1}]})
      response = Billing::Handler::Entities::Asset.new(params: params[:subscription], existing_addons: params[:subscription][:addons].deep_dup).perform
      assert_equal response, asset_entity_response.merge({result: [{id: "unlimited_packet_v3", quantity: 1}], resync: true, asset_size: nil})
    end

    it 'Should give same response as cb: 500-pack-1 db < 500 without resync' do
      allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:db_assets).and_return(rand(200..500))
      params = ubx_subscription_object({addons: [{id: '500_packet_v3', quantity: 1}]})
      response = Billing::Handler::Entities::Asset.new(params: params[:subscription], existing_addons: params[:subscription][:addons].deep_dup).perform
      assert_equal response, asset_entity_response.merge({result: [{id: "500_packet_v3", quantity: 1}], resync: false, asset_size: 500})
    end

    it 'Should give 2 500 apck v3 if db > 500 with unit price with resync' do
      allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:db_assets).and_return(rand(601..900))
      params = ubx_subscription_object({addons: [{id: '500_packet_v3', quantity: 1, unit_price: 200}]})
      response = Billing::Handler::Entities::Asset.new(params: params[:subscription], existing_addons: params[:subscription][:addons].deep_dup).perform
      assert_equal response, asset_entity_response.merge({result: [{id: "500_packet_v3", quantity: 2, unit_price: 200}], resync: true, asset_size: 1000})
    end

    it 'Should give unlimited asset pack if db > 20000' do
      allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:db_assets).and_return(rand(20101..20210))
      params = ubx_subscription_object({addons: [{id: '500_packet_v3', quantity: 10, unit_price: 500}]})
      response = Billing::Handler::Entities::Asset.new(params: params[:subscription], existing_addons: params[:subscription][:addons].deep_dup).perform
      assert_equal response, asset_entity_response.merge({result: [{id: "unlimited_packet_v3", quantity: 1}], resync: true, asset_size: nil})
    end
  end

  # Testing Class method
  context 'downgrade?' do
    it 'should return false if new asset is unlimited' do
      expect(described_class.downgrade?({ asset_size: nil }, @account.subscription)).to eq(false)
    end

    it 'should return true if new asset is lesser than old asset size' do
      allow_any_instance_of(Subscription).to receive(:asset_size).and_return(1500)
      expect(described_class.downgrade?({ asset_size: 1000 }, @account.subscription)).to eq(true)
    end

    it 'should return true if old asset is unlimited and new asset is not' do
      allow_any_instance_of(Subscription).to receive(:asset_size).and_return(nil)
      expect(described_class.downgrade?({ asset_size: 1000 }, @account.subscription)).to eq(true)
    end

    it 'should return false if new asset is greater than old asset size' do
      allow_any_instance_of(Subscription).to receive(:asset_size).and_return(1000)
      expect(described_class.downgrade?({ asset_size: 1500 }, @account.subscription)).to eq(false)
    end
  end
end
