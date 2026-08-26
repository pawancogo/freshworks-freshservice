# frozen_string_literal: true

require 'spec_helper'

RSpec.describe AlohaSignupResponseBlueprint, type: :blueprint do
  def subscription_from_cache_double(subscription_plan, subscription_plan_id:, subscription_currency_id: 1, renewal_period: 1, currency_name: 'USD', state: 'active')
    double(
      'subscription_from_cache',
      state: state,
      subscription_plan_id: subscription_plan_id,
      subscription_currency_id: subscription_currency_id,
      renewal_period: renewal_period,
      currency_name: currency_name,
      subscription_plan: subscription_plan
    )
  end

  describe 'view :signup_success' do
    subject(:rendered) { described_class.render_as_hash(@account, view: :signup_success, **options) }

    let(:base_options) { { redirect_url: 'https://signup.example/ok', locale: 'en', misc: {} } }
    let(:options) { base_options }

    def stub_account_field_dependencies(account, subscription_plan_id:, full_domain:, helpdesk_name: 'Helpdesk', mode: 'itsm', account_additional_settings: :default)
      subscription = double('subscription', state: 'active', subscription_plan_id: subscription_plan_id)
      allow(account).to receive(:subscription).and_return(subscription)
      allow(account).to receive(:system_user_from_cache).and_return(double('system_user', id: 42))
      allow(account).to receive(:helpdesk_name).and_return(helpdesk_name)
      allow(account).to receive(:mode).and_return(mode)
      aas = ( account_additional_settings == :default ) ? double('account_additional_settings', date_format: 1, additional_settings: {}) : account_additional_settings
      allow(account).to receive(:account_additional_settings_from_cache).and_return(aas)
      allow(account).to receive(:full_domain).and_return(full_domain)
    end

    def stub_ubx_config_for_plan13
      stub_const(
        'Billing::UBX_CONFIG',
        'unified_billing' => { 'access_token' => 'unified-access-token' },
        'access_token' => { 1 => 'usd-access-key', 3 => 'inr-access-key' }
      )
    end

    shared_context 'aloha signup plan 13 subscription cache' do
      let(:subscription_plan) { instance_double(SubscriptionPlan, canon_name: :pro) }
      let(:subscription_cache) { subscription_from_cache_double(subscription_plan, subscription_plan_id: 13) }
      let(:aloha_mode) { 'itsm' }
      let(:aloha_account_additional_settings) { :default }
      let(:aloha_conversion_metric) { nil }
      let(:aloha_itam_device42) { false }

      before do
        allow(@account).to receive(:subscription_from_cache).and_return(subscription_cache)
        stub_account_field_dependencies(
          @account,
          subscription_plan_id: 13,
          full_domain: 'acme.freshservice.com',
          mode: aloha_mode,
          account_additional_settings: aloha_account_additional_settings
        )
        allow(@account).to receive(:name).and_return('Acme Inc')
        allow(@account).to receive(:time_zone).and_return('UTC')
        allow(@account).to receive(:conversion_metric).and_return(aloha_conversion_metric)
        allow(@account).to receive(:itam_powered_from_device42?).and_return(aloha_itam_device42)
        stub_ubx_config_for_plan13
      end
    end

    context 'with subscription cache for plan 13 (no CB product id)' do
      include_context 'aloha signup plan 13 subscription cache'

      let(:expected_account_extensions) do
        {
          subscription_state: 'active',
          subscription_plan_id: 13,
          external_domain: 'acme.freshservice.com',
          helpdesk_name: 'Helpdesk',
          system_user_id: 42,
          date_format: '1',
          time_format: FsTimeFormat::TIME_FORMATS[:default],
          itam_version: AccountConstants::FRESHSERVICE_ITAM_VERSION
        }
      end

      context 'redirect_url field' do
        it 'returns redirect_url from options' do
          expect(rendered[:redirect_url]).to eq('https://signup.example/ok')
        end
      end

      context 'callback_domain field' do
        it 'returns full_domain' do
          expect(rendered[:callback_domain]).to eq('acme.freshservice.com')
        end
      end

      context 'account field' do
        context 'when locale is present' do
          it 'includes id, domain, name, locale, timezone, type, and account_extensions' do
            expect(rendered[:account]).to eq(
              id: @account.id,
              domain: 'acme.freshservice.com',
              name: 'Acme Inc',
              type: 'ITSM',
              locale: 'en',
              timezone: 'UTC',
              account_extensions: expected_account_extensions
            )
          end
        end

        context 'when account mode is MSP' do
          let(:aloha_mode) { 'msp' }

          it 'sets type to MSP' do
            expect(rendered[:account][:type]).to eq('MSP')
          end
        end

        context 'when account_additional_settings is nil' do
          let(:aloha_account_additional_settings) { nil }

          it 'sets date_format to nil (account_extensions is not compacted) and falls back to default time_format' do
            ext = rendered[:account][:account_extensions]
            expect(ext[:date_format]).to be_nil
            expect(ext[:time_format]).to eq(FsTimeFormat::TIME_FORMATS[:default])
            expect(ext[:itam_version]).to eq(AccountConstants::FRESHSERVICE_ITAM_VERSION)
          end
        end

        context 'when additional_settings includes time_format' do
          let(:aloha_account_additional_settings) do
            double(
              'account_additional_settings',
              date_format: 2,
              additional_settings: { time_format: '%I:%M %p' }
            )
          end

          it 'uses time_format from additional_settings' do
            expect(rendered[:account][:account_extensions][:time_format]).to eq('%I:%M %p')
          end
        end

        context 'when additional_settings is nil' do
          let(:aloha_account_additional_settings) do
            double('account_additional_settings', date_format: 1, additional_settings: nil)
          end

          it 'falls back to default time_format' do
            expect(rendered[:account][:account_extensions][:time_format]).to eq(FsTimeFormat::TIME_FORMATS[:default])
          end
        end

        context 'when itam_powered_from_device42? is true' do
          let(:aloha_itam_device42) { true }

          it 'sets itam_version to Device42 in account_extensions' do
            expect(rendered[:account][:account_extensions][:itam_version]).to eq(AccountConstants::DEVICE42_ITAM_VERSION)
          end
        end

        context 'when locale is nil' do
          let(:options) { base_options.merge(locale: nil) }

          it 'omits locale via compact' do
            expect(rendered[:account]).to eq(
              id: @account.id,
              domain: 'acme.freshservice.com',
              name: 'Acme Inc',
              type: 'ITSM',
              timezone: 'UTC',
              account_extensions: expected_account_extensions
            )
          end
        end
      end

      context 'access_key field' do
        context 'when product_id is absent and conversion_metric is absent' do
          it 'uses access_token keyed by subscription_currency_id' do
            expect(rendered[:access_key]).to eq('usd-access-key')
          end
        end

        context 'when product_id is absent and country maps to a billing currency' do
          let(:aloha_conversion_metric) { double('conversion_metric', country: 'INDIA') }

          it 'uses access_token keyed by mapped currency id (INR)' do
            expect(rendered[:access_key]).to eq('inr-access-key')
          end
        end
      end

      context 'misc field' do
        context 'when misc is blank' do
          let(:options) { base_options.merge(misc: nil) }

          it 'merges plan_id and native itam metadata' do
            expect(rendered[:misc]).to eq(
              'plan_id' => 'pro_monthly',
              'itam' => { provider: Ubx::Constants::FRESHSERVICE, visible_as_plan: false }
            )
          end
        end

        context 'when misc is strong parameters' do
          let(:misc_params) { ActionController::Parameters.new(foo: 'bar', nested: { a: 1 }) }

          let(:options) { base_options.merge(misc: misc_params) }

          it 'deep_stringifies misc and merges plan_id and itam' do
            expect(rendered[:misc]['foo']).to eq('bar')
            expect(rendered[:misc]['nested']).to eq('a' => 1)
            expect(rendered[:misc]['plan_id']).to eq('pro_monthly')
          end
        end

        context 'when misc raises during to_unsafe_h' do
          let(:bad_misc) do
            bad = double('bad_misc')
            allow(bad).to receive(:blank?).and_return(false)
            allow(bad).to receive(:to_unsafe_h).and_raise(StandardError, 'unsafe')
            bad
          end

          let(:options) { base_options.merge(misc: bad_misc) }

          it 'rescues and uses an empty base hash' do
            expect(rendered[:misc]).to eq(
              'plan_id' => 'pro_monthly',
              'itam' => { provider: Ubx::Constants::FRESHSERVICE, visible_as_plan: false }
            )
          end
        end

        context 'when itam_powered_from_device42? is true' do
          let(:aloha_itam_device42) { true }

          it 'uses itim_meta_data for itam' do
            expect(rendered[:misc]['itam']).to eq(
              provider: Ubx::Constants::ITIM,
              visible_as_plan: true
            )
          end
        end

        context 'when misc is an empty hash' do
          let(:options) { base_options.merge(misc: {}) }

          it 'treats blank misc like nil and merges plan_id and itam' do
            expect(rendered[:misc]).to eq(
              'plan_id' => 'pro_monthly',
              'itam' => { provider: Ubx::Constants::FRESHSERVICE, visible_as_plan: false }
            )
          end
        end

        context 'when misc includes nil values' do
          let(:options) { base_options.merge(misc: ActionController::Parameters.new('extra' => nil, 'tag' => 'x')) }

          it 'drops nil entries from merged misc via compact' do
            expect(rendered[:misc]).to include('plan_id' => 'pro_monthly', 'tag' => 'x')
            expect(rendered[:misc]).not_to have_key('extra')
          end
        end

        context 'plan_id branch' do
          context 'when subscription has no product id (old CB plan id)' do
            it 'uses cb_old_version_plan_id' do
              expect(rendered[:misc]['plan_id']).to eq('pro_monthly')
            end
          end
        end
      end
    end

    context 'with subscription cache for plan 17 (CB product id present)' do
      let(:subscription_plan) { instance_double(SubscriptionPlan, canon_name: :businessteampro) }
      let(:subscription_cache) { subscription_from_cache_double(subscription_plan, subscription_plan_id: 17) }

      before do
        allow(@account).to receive(:subscription_from_cache).and_return(subscription_cache)
        stub_account_field_dependencies(@account, subscription_plan_id: 17, full_domain: 'bt.freshservice.com')
        allow(@account).to receive(:name).and_return('BT Co')
        allow(@account).to receive(:time_zone).and_return('America/Los_Angeles')
        allow(@account).to receive(:conversion_metric).and_return(nil)
        allow(@account).to receive(:itam_powered_from_device42?).and_return(false)
        stub_const(
          'Billing::UBX_CONFIG',
          'unified_billing' => { 'access_token' => 'unified-access-token' },
          'access_token' => { 1 => 'usd-access-key' }
        )
      end

      let(:options) { base_options.merge(locale: 'fr') }

      context 'misc field' do
        context 'plan_id branch' do
          context 'when subscription has a product id (new CB plan id)' do
            it 'uses cb_new_version_plan_id' do
              expect(rendered[:misc]['plan_id']).to eq('businessteam_pro_usd_monthly')
            end
          end
        end
      end

      context 'access_key field' do
        context 'when product_id is present' do
          it 'uses unified_billing access_token' do
            expect(rendered[:access_key]).to eq('unified-access-token')
          end
        end
      end
    end

    context 'when country is present but not in COUNTRY_MAPPING' do
      let(:subscription_plan) { instance_double(SubscriptionPlan, canon_name: :pro) }
      let(:subscription_cache) { subscription_from_cache_double(subscription_plan, subscription_plan_id: 13, subscription_currency_id: 4) }

      let(:conversion_metric) { double('conversion_metric', country: 'Narnia') }

      before do
        allow(@account).to receive(:subscription_from_cache).and_return(subscription_cache)
        stub_account_field_dependencies(@account, subscription_plan_id: 13, full_domain: 'acme.freshservice.com')
        allow(@account).to receive(:name).and_return('Acme Inc')
        allow(@account).to receive(:time_zone).and_return('UTC')
        allow(@account).to receive(:conversion_metric).and_return(conversion_metric)
        allow(@account).to receive(:itam_powered_from_device42?).and_return(false)
        stub_const(
          'Billing::UBX_CONFIG',
          'unified_billing' => { 'access_token' => 'unified-access-token' },
          'access_token' => { 4 => 'aud-access-key' }
        )
      end

      let(:options) { base_options }

      context 'access_key field' do
        it 'falls back to subscription_currency_id for currency_id' do
          expect(rendered[:access_key]).to eq('aud-access-key')
        end
      end
    end
  end

  describe 'private class helpers' do
    let(:subscription_plan13) { instance_double(SubscriptionPlan, canon_name: :pro) }
    let(:subscription_cache13) { subscription_from_cache_double(subscription_plan13, subscription_plan_id: 13) }
    let(:subscription_plan17) { instance_double(SubscriptionPlan, canon_name: :businessteampro) }
    let(:subscription_cache17) { subscription_from_cache_double(subscription_plan17, subscription_plan_id: 17) }

    describe '.normalize_request_misc' do
      it 'returns an empty hash when misc is nil' do
        expect(described_class.send(:normalize_request_misc, nil)).to eq({})
      end

      it 'returns an empty hash when misc is a blank hash' do
        expect(described_class.send(:normalize_request_misc, {})).to eq({})
      end

      it 'returns an empty hash when misc is a blank string' do
        expect(described_class.send(:normalize_request_misc, '')).to eq({})
      end

      it 'deep_stringifies strong parameters' do
        params = ActionController::Parameters.new('x' => 1)
        expect(described_class.send(:normalize_request_misc, params)).to eq('x' => 1)
      end

      it 'rescues StandardError from to_unsafe_h' do
        bad = double('bad_misc')
        allow(bad).to receive(:blank?).and_return(false)
        allow(bad).to receive(:to_unsafe_h).and_raise(StandardError, 'boom')
        expect(described_class.send(:normalize_request_misc, bad)).to eq({})
      end

      it 'rescues StandardError from deep_stringify_keys' do
        bad = double('bad_misc')
        allow(bad).to receive(:blank?).and_return(false)
        unsafe = { 'x' => 1 }
        allow(bad).to receive(:to_unsafe_h).and_return(unsafe)
        allow(unsafe).to receive(:deep_stringify_keys).and_raise(StandardError, 'stringify failed')
        expect(described_class.send(:normalize_request_misc, bad)).to eq({})
      end
    end

    describe '.native_itam_meta_data' do
      it 'returns Freshservice ITAM defaults' do
        expect(described_class.send(:native_itam_meta_data)).to eq(
          provider: Ubx::Constants::FRESHSERVICE,
          visible_as_plan: false
        )
      end
    end

    describe '.itim_meta_data' do
      it 'returns ITIM provider metadata' do
        expect(described_class.send(:itim_meta_data)).to eq(
          provider: Ubx::Constants::ITIM,
          visible_as_plan: true
        )
      end
    end

    describe '.currency_id' do
      it 'returns subscription_currency_id when conversion country is not mapped' do
        account = double('Account')
        allow(account).to receive(:subscription_from_cache).and_return(subscription_cache13)
        allow(account).to receive(:conversion_metric).and_return(nil)
        expect(described_class.send(:currency_id, account)).to eq(1)
      end

      it 'returns subscription_currency_id when country is an empty string' do
        account = double('Account')
        allow(account).to receive(:subscription_from_cache).and_return(subscription_cache13)
        allow(account).to receive(:conversion_metric).and_return(double(country: ''))
        expect(described_class.send(:currency_id, account)).to eq(1)
      end

      it 'returns mapped currency id when country is in COUNTRY_MAPPING' do
        account = double('Account')
        allow(account).to receive(:subscription_from_cache).and_return(subscription_cache13)
        allow(account).to receive(:conversion_metric).and_return(double(country: 'INDIA'))
        expect(described_class.send(:currency_id, account)).to eq(3)
      end

      it 'normalizes country with upcase before COUNTRY_MAPPING lookup' do
        account = double('Account')
        allow(account).to receive(:subscription_from_cache).and_return(subscription_cache13)
        allow(account).to receive(:conversion_metric).and_return(double(country: 'india'))
        expect(described_class.send(:currency_id, account)).to eq(3)
      end
    end

    describe '.currency_access_key' do
      before do
        stub_const(
          'Billing::UBX_CONFIG',
          'unified_billing' => { 'access_token' => 'unified-token' },
          'access_token' => { 1 => 'key-usd', 3 => 'key-inr' }
        )
      end

      it 'uses unified billing token when product_id is present' do
        account = double('Account')
        allow(account).to receive(:subscription_from_cache).and_return(subscription_cache17)
        allow(account).to receive(:conversion_metric).and_return(nil)
        expect(described_class.send(:currency_access_key, account)).to eq('unified-token')
      end

      it 'uses access_token by currency_id when product_id is absent' do
        account = double('Account')
        allow(account).to receive(:subscription_from_cache).and_return(subscription_cache13)
        allow(account).to receive(:conversion_metric).and_return(nil)
        expect(described_class.send(:currency_access_key, account)).to eq('key-usd')
      end
    end

    describe '.product_id' do
      it 'returns the CB product id for the subscription plan when present' do
        account = double('Account')
        allow(account).to receive(:subscription_from_cache).and_return(subscription_cache17)
        expect(described_class.send(:product_id, account)).to eq('businessteam')
      end

      it 'returns nil when the plan has no CB product id' do
        account = double('Account')
        allow(account).to receive(:subscription_from_cache).and_return(subscription_cache13)
        expect(described_class.send(:product_id, account)).to be_nil
      end
    end

    describe '.cb_old_version_plan_id' do
      it 'joins canon name and billing period token' do
        account = double('Account')
        allow(account).to receive(:subscription_from_cache).and_return(subscription_cache13)
        expect(described_class.send(:cb_old_version_plan_id, account)).to eq('pro_monthly')
      end
    end

    describe '.cb_new_version_plan_id' do
      it 'builds the new-format plan id from subscription fields' do
        account = double('Account')
        allow(account).to receive(:subscription_from_cache).and_return(subscription_cache17)
        expect(described_class.send(:cb_new_version_plan_id, account)).to eq('businessteam_pro_usd_monthly')
      end
    end

    describe '.plan_id' do
      it 'returns cb_new_version_plan_id when product_id is present' do
        account = double('Account')
        allow(account).to receive(:subscription_from_cache).and_return(subscription_cache17)
        expect(described_class.send(:plan_id, account)).to eq('businessteam_pro_usd_monthly')
      end

      it 'returns cb_old_version_plan_id when product_id is absent' do
        account = double('Account')
        allow(account).to receive(:subscription_from_cache).and_return(subscription_cache13)
        expect(described_class.send(:plan_id, account)).to eq('pro_monthly')
      end
    end
  end
end
