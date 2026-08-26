# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Billing::Handler::Entities::Fsitim do
  def fsitim_entity_response(options = {})
    {
      result: options.fetch(:result, []),
      resync: options.fetch(:resync, false)
    }
  end

  let!(:base_params) { ubx_subscription_object[:subscription] }

  context 'when plan Enterprise and addons as D42 TC-61804412' do
    context 'when D42 API returns usage and packs need resync' do
      let(:mru_details_endpoint) { Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:mru_details] }
      let(:mock_api_client) { instance_double(Itam::Utils::ApiClientService) }
      let(:d42_usage_response) do
        { free_itim_provided: 100, itim_packs_required: 3, total_itim_consumed: 10,
          total_itim_count_including_free_and_paid: 100, plan_name: 'Pro' }
      end

      before do
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
        allow(Itam::Utils::ApiClientService).to receive(:new).and_return(mock_api_client)
        allow(mock_api_client).to receive(:get).with({}, mru_details_endpoint).and_return(d42_usage_response)
      end

      it 'returns resync response TC-61804412' do
        handler = described_class.new(params: base_params, existing_addons: [{ id: 'fsitim_pro_usd_monthly', quantity: 1, unit_price: 200 }])
        expect(handler.perform).to eq(fsitim_entity_response(result: [{ id: 'fsitim_pro_usd_monthly', quantity: 3 }], resync: true))
      end
    end

    context 'when plan is non-ITIM' do
      it 'returns empty response' do
        handler = described_class.new(params: base_params, existing_addons: [])
        allow(handler).to receive(:non_itim_plan?).and_return(true)
        expect(handler.perform).to eq(fsitim_entity_response(result: [], resync: false))
      end
    end
  end

  context 'when D42 packs are below required TC-61804402' do
    let(:usage_details) do
      { itim_packs_required: 3, total_itim_consumed: 10, total_itim_count_including_free_and_paid: 100, plan_name: 'Pro', free_itim_provided: 100 }
    end

    before do
      allow(described_class).to receive(:fsitim_usage_details).and_return(usage_details)
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
    end

    it 'returns corrected addon pack with resync true' do
      addons = [{ id: 'fsitim_pro_usd_monthly', quantity: 1, unit_price: 200 }, { id: 'freshservice_pro_usd_monthly', quantity: 1, unit_price: 200 }]
      @account.subscription.renewal_period = 6
      @account.subscription.save
      params = ubx_subscription_object({ addons: addons, billing_period: 6 })[:subscription]
      handler = described_class.new(params: params, existing_addons: addons.deep_dup)
      allow(handler).to receive(:non_itim_plan?).and_return(false)
      expect(handler.perform).to eq(fsitim_entity_response(result: [{ id: 'fsitim_pro_usd_monthly', quantity: 3, unit_price: 200 }], resync: true))
    end

    it 'returns corrected addon pack with resync false' do
      addons = [{ id: 'fsitim_pro_usd_monthly', quantity: 1, unit_price: 200 }, { id: 'freshservice_pro_usd_monthly', quantity: 1, unit_price: 200 }]
      @account.subscription.renewal_period = 6
      @account.subscription.save
      allow(described_class).to receive(:fsitim_usage_details).and_return({itim_packs_required: 1, total_itim_consumed: 10, total_itim_count_including_free_and_paid: 100, plan_name: 'Pro', free_itim_provided: 100 })
      params = ubx_subscription_object({ addons: addons, billing_period: 6 })[:subscription]
      handler = described_class.new(params: params, existing_addons: addons.deep_dup)
      allow(handler).to receive(:non_itim_plan?).and_return(false)
      expect(handler.perform).to eq(fsitim_entity_response(result: [{ id: 'fsitim_pro_usd_monthly', quantity: 1, unit_price: 200 }], resync: false))
    end

    it 'returns corrected addon pack with resync true without unit price' do
      addons = [ { id: 'fsitim_pro_usd_monthly', quantity: 1}, { id: 'freshservice_pro_usd_monthly', quantity: 1, unit_price: 200 } ]
      @account.subscription.renewal_period = 6
      @account.subscription.save
      params = ubx_subscription_object({ addons: addons, billing_period: 6 })[:subscription]
      handler = described_class.new(params: params, existing_addons: addons.deep_dup)
      allow(handler).to receive(:non_itim_plan?).and_return(false)
      expect(handler.perform).to eq(fsitim_entity_response(result: [{ id: 'fsitim_pro_usd_monthly', quantity: 3}], resync: true))
    end
  end

  context 'when D42 packs meet or exceed required TC-61804403' do
    let(:usage_details) do
      { itim_packs_required: 3, total_itim_consumed: 10, total_itim_count_including_free_and_paid: 600, plan_name: 'Pro', free_itim_provided: 100 }
    end

    before do
      allow(described_class).to receive(:fsitim_usage_details).and_return(usage_details)
    end

    it 'returns CB addons with resync false' do
      addon = { id: 'fsitim_pro_usd_monthly', quantity: 5, unit_price: 200 }
      params = ubx_subscription_object({ addons: [addon] })[:subscription]
      handler = described_class.new(params: params, existing_addons: [addon].deep_dup)
      expect(handler.perform).to eq(fsitim_entity_response(result: [], resync: false))
    end
  end

  context 'populate_errors TC-61804418' do
    before do
      allow(I18n).to receive(:t).with('js_translations.downgrade_policy.assets').and_return('Assets')
      allow(I18n).to receive(:t).with('activerecord.errors.ubx.entities_count', count: 12, entity: 'Assets').and_return('12 Assets')
      allow(Billing::Service::ItimService).to receive(:fetch_itim_usage_details).and_return({ total_itim_count_including_free_and_paid: 1100, free_itim_provided: 100, total_itim_consumed: 12 })
    end

    it 'uses i18n with db asset count and entity label' do
      handler = described_class.new(params: base_params, existing_addons: [])
      expect(handler.populate_errors).to eq('12 Assets')
    end
  end

  context 'downgrade?' do
    context 'when new purchase is lower than current' do
      before do
        allow(described_class).to receive(:fsitim_usage_details).and_return({ total_itim_count_including_free_and_paid: 1100, free_itim_provided: 100 })
      end

      it 'returns true' do
        expect(described_class.downgrade?({ fsitim: 1 }, @account.subscription)).to eq(true)
      end
    end

    context 'when new purchase is higher than current' do
      before do
        allow(described_class).to receive(:fsitim_usage_details)
          .and_return({ total_itim_count_including_free_and_paid: 110, free_itim_provided: 100 })
      end

      it 'returns false' do
        expect(described_class.downgrade?({ fsitim: 12 }, @account.subscription)).to eq(false)
      end
    end
  end

  context 'fsitim_asset_addon_id' do
    it 'returns the first fsitim addon id' do
      addons = [{ id: 'fsitim_pro_usd_monthly', quantity: 1, unit_price: 200 }]
      expect(described_class.fsitim_asset_addon_id(addons)).to eq('fsitim_pro_usd_monthly')
    end

    it 'returns the first fsitim addon id without unit price' do
      addons = [{ id: 'fsitim_pro_usd_monthly', quantity: 1 }]
      expect(described_class.fsitim_asset_addon_id(addons)).to eq('fsitim_pro_usd_monthly')
    end

    it 'returns the first fsitim addon id without unit price' do
      allow(Billing::Service::ItimService).to receive(:fetch_itim_usage_details).and_return({ total_itim_count_including_free_and_paid: 1100, free_itim_provided: 100, total_itim_consumed: 12, plan_name: 'Pro' })
      addons = [{ id: 'freshservice_pro_usd_monthly', quantity: 1 }]
      expect(described_class.fsitim_asset_addon_id(addons)).to eq('fsitim_pro_usd_monthly')
    end

    it 'returns the first fsitim addon id with halfyearly billing_period' do
      @account.subscription.renewal_period = 6
      @account.subscription.save(validate: false)
      allow(Billing::Service::ItimService).to receive(:fetch_itim_usage_details).and_return({ total_itim_count_including_free_and_paid: 1100, free_itim_provided: 100, total_itim_consumed: 12, plan_name: 'Pro' })
      addons = [{ id: 'freshservice_pro_usd_monthly', quantity: 1 }]
      expect(described_class.fsitim_asset_addon_id(addons)).to eq('fsitim_pro_usd_halfyearly')
    end
  end

  context 'fsitim_usage_details' do
    it 'logs error and returns nil when D42 service fails' do
      allow(Billing::Service::ItimService).to receive(:fetch_itim_usage_details).and_raise('D42 error')
      expect(Rails.logger).to receive(:error).with(/^Exception occurred in retrieve_addons::#{Account.current.id}\nD42 error/)
      expect(described_class.fsitim_usage_details).to be_nil
    end
  end
end