# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Saas::SubscriptionActions, type: :service do

  context 'plan changed' do

    it 'raise exception on plan got upgraded' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      allow_any_instance_of(described_class).to receive(:construct_feature_list).and_raise(RuntimeError)
      expect(NewRelic::Agent).to receive(:notice_error).at_least(:once)
      expect { Saas::SubscriptionActions.new.change_plan(Account.current, @account.subscription.dup, []) }.to raise_error(RuntimeError)
    end

    it 'should not raised exception on plan got downgraded' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      Saas::SubscriptionActions.new.change_plan(Account.current, @account.subscription.dup, [])
      expect { Saas::SubscriptionActions.new.change_plan(Account.current, @account.subscription.dup, []) }.not_to raise_error(RuntimeError)
    end

    it 'should seed the fature for plan changed' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      Saas::SubscriptionActions.new.change_plan(Account.current, @account.subscription.dup, [])
      allow(Erm).to receive(:enabled_for_plan?).and_return true
      expect { Saas::SubscriptionActions.new.change_plan(Account.current, @account.subscription.dup, []) }.not_to raise_error(RuntimeError)
    end
  end

  describe '#handle_itam_features' do
    let(:subscription_actions) { Saas::SubscriptionActions.new }
    let(:account) { Account.current }
    let(:existing_ft) { [] }
    let(:new_features) { [] }
    let(:options) { { new_subscription: :pro } }

    before do
      @account ||= Account.first
      @account.make_current
    end

    context 'when itam_powered_from_device42? is true (Device42)' do
      before do
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:itam_powered_from_device42?).and_return(true)
      end

      context 'with no addons and itim_plan?(new_subscription) false' do
        let(:existing_addons) { [] }

        before { allow(::Subscription).to receive(:itim_plan?).with(options[:new_subscription]).and_return(false) }

        it 'merges ALL_ITIM_FEATURES into existing_ft' do
          subscription_actions.send(:handle_itam_features, account, existing_ft, new_features, existing_addons, options)

          expect(existing_ft).to match_array(Account::ALL_ITIM_FEATURES)
        end
      end

      context 'with addon Freshservice IT Infra Mgmt Growth' do
        let(:addon_growth) { double('Addon', name: 'Freshservice IT Infra Mgmt Growth') }
        let(:existing_addons) { [addon_growth] }

        it 'resolves plan_name to :it_infra_mgmt_growth and merges its features into new_features' do
          growth_features = [:it_infra_mgmt_growth].flat_map { |plan| Account::PLANS_AND_FEATURES.dig(plan, :features).to_a }.uniq.freeze

          subscription_actions.send(:handle_itam_features, account, existing_ft, new_features, existing_addons, options)

          expect(existing_ft).to match_array(Account::ALL_ITIM_FEATURES)
          expect(new_features).to match_array(growth_features)
        end
      end

      context 'with addon Freshservice IT Infra Mgmt Pro' do
        let(:addon_pro) { double('Addon', name: 'Freshservice IT Infra Mgmt Pro') }
        let(:existing_addons) { [addon_pro] }
        let(:pro_features) { [:it_infra_mgmt_growth, :it_infra_mgmt_pro].flat_map { |plan| Account::PLANS_AND_FEATURES.dig(plan, :features).to_a }.uniq.freeze }

        before { allow(subscription_actions).to receive(:construct_feature_list).with(:it_infra_mgmt_pro, [], false).and_return(pro_features) }

        it 'resolves plan_name to :it_infra_mgmt_pro and merges its features into new_features' do
          subscription_actions.send(:handle_itam_features, account, existing_ft, new_features, existing_addons, options)

          expect(existing_ft).to match_array(Account::ALL_ITIM_FEATURES)
          expect(new_features).to match_array(pro_features)
        end
      end

      context 'with addon Freshservice IT Infra Mgmt Enterprise' do
        let(:addon_enterprise) { double('Addon', name: 'Freshservice IT Infra Mgmt Enterprise') }
        let(:existing_addons) { [addon_enterprise] }
        let(:enterprise_features) { [:it_infra_mgmt_growth, :it_infra_mgmt_pro, :it_infra_mgmt_enterprise].flat_map { |plan| Account::PLANS_AND_FEATURES.dig(plan, :features).to_a }.uniq.freeze }

        before { allow(subscription_actions).to receive(:construct_feature_list).with(:it_infra_mgmt_enterprise, [], false).and_return(enterprise_features) }

        it 'resolves plan_name to :it_infra_mgmt_enterprise and merges its features into new_features' do
          subscription_actions.send(:handle_itam_features, account, existing_ft, new_features, existing_addons, options)

          expect(existing_ft).to match_array(Account::ALL_ITIM_FEATURES)
          expect(new_features).to match_array(enterprise_features)
        end
      end

      context 'with no matched addon and itim_plan?(new_subscription) true' do
        let(:existing_addons) { [] }

        before { allow(::Subscription).to receive(:itim_plan?).with(options[:new_subscription]).and_return(true) }

        context 'when subscription is active' do
          let(:growth_features) { [:it_infra_mgmt_growth].flat_map { |plan| Account::PLANS_AND_FEATURES.dig(plan, :features).to_a }.uniq.freeze }

          before do
            subscription_double = double('Subscription', active?: true)
            allow(account).to receive(:subscription_from_cache).and_return(subscription_double)
            allow(subscription_actions).to receive(:construct_feature_list).with(:it_infra_mgmt_growth, [], false).and_return(growth_features)
          end

          it 'uses fallback: yields growth plan features when construct_feature_list is called with growth' do
            subscription_actions.send(:handle_itam_features, account, existing_ft, new_features, existing_addons, options)

            expect(existing_ft).to match_array(Account::ALL_ITIM_FEATURES)
            expect(new_features).to match_array(growth_features)
          end
        end

        context 'when subscription is inactive' do
          before do
            subscription_double = double('Subscription', active?: false)
            allow(account).to receive(:subscription_from_cache).and_return(subscription_double)
          end

          it 'merges enterprise plan features (including dependant delegate_approvals from contract)' do
            enterprise_features = [:it_infra_mgmt_growth, :it_infra_mgmt_pro, :it_infra_mgmt_enterprise].flat_map { |plan| Account::PLANS_AND_FEATURES.dig(plan, :features).to_a }.uniq
            enterprise_features |= Account::DEPENDANT_FEATURES[:contract].to_a

            subscription_actions.send(:handle_itam_features, account, existing_ft, new_features, existing_addons, options)

            expect(existing_ft).to match_array(Account::ALL_ITIM_FEATURES)
            expect(new_features).to match_array(enterprise_features)
          end
        end
      end
    end

    context 'when itam_powered_from_device42? is false (old ITAM)' do
      before do
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:itam_powered_from_device42?).and_return(false)
      end

      context 'when plan is starter (no ITAM features in ITAM_FEATURE_PLANS)' do
        let(:options) { { new_subscription: :starter } }

        it 'merges ITAM_SELECTABLE_FEATURES.keys into existing_ft' do
          subscription_actions.send(:handle_itam_features, account, existing_ft, new_features, [], options)

          expect(existing_ft).to match_array(Account::ITAM_SELECTABLE_FEATURES.keys)
        end

        it 'adds no ITAM selectable features to new_features' do
          subscription_actions.send(:handle_itam_features, account, existing_ft, new_features, [], options)

          expect(new_features).to eq([])
        end
      end

      context 'when plan is pro (ITAM_FEATURE_PLANS includes cmdb, purchase_order, contract)' do
        it 'merges all pro ITAM features into new_features' do
          subscription_actions.send(:handle_itam_features, account, existing_ft, new_features, [], options)

          expect(existing_ft).to match_array(Account::ITAM_SELECTABLE_FEATURES.keys)
          expect(new_features).to contain_exactly(:cmdb, :purchase_order, :contract)
        end
      end

      context 'plan combinations for new_subscription (starter, growth, pro, enterprise)' do
        it 'covers all plan combinations per ITAM_FEATURE_PLANS' do
          expected_by_plan = {
            starter: [],
            growth: [:cmdb, :purchase_order],
            pro: [:cmdb, :purchase_order, :contract],
            enterprise: [:cmdb, :purchase_order, :contract]
          }
          %i[starter growth pro enterprise].each do |plan|
            existing_ft.clear
            new_features.clear
            opts = { new_subscription: plan }

            subscription_actions.send(:handle_itam_features, account, existing_ft, new_features, [], opts)

            expect(existing_ft).to match_array(Account::ITAM_SELECTABLE_FEATURES.keys)
            expect(new_features).to match_array(expected_by_plan[plan])
          end
        end
      end
    end
  end

  describe '#handle_chat_agent_studio_on_plan_change' do
    let(:subscription_actions) { Saas::SubscriptionActions.new }
    let(:account) { Account.current }
    let(:existing_ft) { [] }
    let(:new_features) { [] }
    let(:options) { { new_subscription: :starter } }
    let(:redis_switch_enabled) { false }

    before do
      allow(BaseRedis).to receive(:key_exists?)
        .with(Itil::RedisKeys::CHAT_AGENT_STUDIO_PLAN_CHANGE)
        .and_return(redis_switch_enabled)
    end

    context 'when plan-change redis switch is disabled' do
      it 'does not mutate feature arrays' do
        subscription_actions.send(:handle_chat_agent_studio_on_plan_change, account, existing_ft, new_features, options)

        expect(existing_ft).to eq([])
        expect(new_features).to eq([])
      end
    end

    context 'when plan-change redis switch is enabled' do
      let(:redis_switch_enabled) { true }

      context 'when new subscription is growth' do
        let(:options) { { new_subscription: :growth } }

        it 'adds chat_ai_agent to new features' do
          subscription_actions.send(:handle_chat_agent_studio_on_plan_change, account, existing_ft, new_features, options)

          expect(new_features).to include(:chat_ai_agent)
        end
      end

      context 'when new subscription is pro' do
        let(:options) { { new_subscription: :pro } }

        it 'adds chat_ai_agent to new features' do
          subscription_actions.send(:handle_chat_agent_studio_on_plan_change, account, existing_ft, new_features, options)

          expect(new_features).to include(:chat_ai_agent)
        end
      end

      context 'when new subscription is neither growth nor pro' do
        context 'when chat_ai_agent is currently in new_features' do
          let(:new_features) { [:chat_ai_agent, :other_feature] }

          it 'removes chat_ai_agent from new features' do
            subscription_actions.send(:handle_chat_agent_studio_on_plan_change, account, existing_ft, new_features, options)

            expect(new_features).not_to include(:chat_ai_agent)
            expect(new_features).to include(:other_feature)
          end
        end

        context 'when chat_ai_agent is not currently in new_features' do
          let(:new_features) { [:other_feature] }

          it 'keeps new features unchanged' do
            subscription_actions.send(:handle_chat_agent_studio_on_plan_change, account, existing_ft, new_features, options)

            expect(new_features).to eq([:other_feature])
          end
        end
      end
    end
  end

  describe '#handle_route_iq_for_downgrade' do
    let(:subscription_actions) { Saas::SubscriptionActions.new }
    let(:account) { Account.current }
    let(:existing_ft) { [] }

    context 'when route_iq is enabled and new subscription plan does not support route_iq' do
      let(:options) { { new_subscription: :starter } }

      it 'adds route_iq to existing features to be removed' do
        allow(account).to receive(:route_iq_enabled?).and_return(true)

        subscription_actions.send(:handle_route_iq_for_downgrade, account, existing_ft, options)

        expect(existing_ft).to include(:route_iq)
      end
    end

    context 'when route_iq is enabled and new subscription plan supports route_iq' do
      let(:options) { { new_subscription: :pro } }

      it 'does not add route_iq to existing features' do
        allow(account).to receive(:route_iq_enabled?).and_return(true)

        subscription_actions.send(:handle_route_iq_for_downgrade, account, existing_ft, options)

        expect(existing_ft).not_to include(:route_iq)
      end
    end

    context 'when route_iq is disabled' do
      let(:options) { { new_subscription: :starter } }

      it 'does not add route_iq to existing features' do
        allow(account).to receive(:route_iq_enabled?).and_return(false)

        subscription_actions.send(:handle_route_iq_for_downgrade, account, existing_ft, options)

        expect(existing_ft).not_to include(:route_iq)
      end
    end
  end

  describe '#handle_skill_based_routing_for_downgrade' do
    let(:subscription_actions) { Saas::SubscriptionActions.new }
    let(:account) { Account.current }
    let(:existing_ft) { [] }

    context 'when skill_based_routing is enabled and new subscription plan does not support skill_based_routing' do
      let(:options) { { new_subscription: :starter } }

      it 'adds skill_based_routing to existing features to be removed' do
        allow(account).to receive(:skill_based_routing_enabled?).and_return(true)

        subscription_actions.send(:handle_skill_based_routing_for_downgrade, account, existing_ft, options)

        expect(existing_ft).to include(:skill_based_routing)
      end
    end

    context 'when skill_based_routing is enabled and new subscription plan supports skill_based_routing' do
      let(:options) { { new_subscription: :enterprise } }

      it 'does not add skill_based_routing to existing features' do
        allow(account).to receive(:skill_based_routing_enabled?).and_return(true)

        subscription_actions.send(:handle_skill_based_routing_for_downgrade, account, existing_ft, options)

        expect(existing_ft).not_to include(:skill_based_routing)
      end
    end

    context 'when skill_based_routing is disabled' do
      let(:options) { { new_subscription: :starter } }

      it 'does not add skill_based_routing to existing features' do
        allow(account).to receive(:skill_based_routing_enabled?).and_return(false)

        subscription_actions.send(:handle_skill_based_routing_for_downgrade, account, existing_ft, options)

        expect(existing_ft).not_to include(:skill_based_routing)
      end
    end
  end
end
