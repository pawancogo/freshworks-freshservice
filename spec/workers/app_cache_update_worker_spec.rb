# frozen_string_literal: true

require 'spec_helper'

RSpec.describe AppCacheUpdateWorker, type: :worker do
  let(:shard_name) { 'shard_1' }
  let(:plan_id) { 1 }
  let(:portal_app_cache_version) { Portal::APP_CACHE_VERSION }
  let(:args) { { shard_name: shard_name, plan_id: plan_id } }
  let(:portal) { @account.main_portal }
  let(:test_request) { instance_double(ActionDispatch::TestRequest) }
  let(:test_response) { instance_double(ActionDispatch::Response) }
  let(:support_controller) { instance_double(Theme::SupportController) }
  let(:support_v2_controller) { instance_double(Theme::SupportV2Controller) }
  let(:cache_key) { 'test_cache_key' }

  before do
    allow(ActionDispatch::TestRequest).to receive(:create).and_return(test_request)
    allow(ActionDispatch::Response).to receive(:new).and_return(test_response)
    allow(portal).to receive(:portal_url).and_return('test.freshservice.com')
    allow(portal).to receive(:portal_designer?).and_return(false)
  end

  describe '.conditions_for_tenant_scoper' do
    context 'when last_processed_account exists' do
      before do
        allow(BaseRedis).to receive(:get_key).with("#{portal_app_cache_version}_lpa_#{shard_name}_#{plan_id}").and_return(5)
      end

      it 'returns conditions with last_processed_account' do
        result = described_class.conditions_for_tenant_scoper(args)
        expect(result[:conditions]).to include("accounts.id > 5 AND subscription_plan_id = #{plan_id} AND subscriptions.state = 'active'")
      end
    end

    context 'when last_processed_account does not exist' do
      before do
        allow(BaseRedis).to receive(:get_key).with("#{portal_app_cache_version}_lpa_#{shard_name}_#{plan_id}").and_return(nil)
      end

      it 'returns default conditions' do
        result = described_class.conditions_for_tenant_scoper(args)
        expect(result[:conditions]).to include("accounts.id > 0 AND subscription_plan_id = #{plan_id} AND subscriptions.state = 'active'")
      end
    end
  end

  describe '.process_per_tenant' do
    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:portals).and_return([portal])
      allow(account).to receive(:full_domain).and_return('test.freshservice.com')
    end

    context 'when account uses support_v2' do
      before do
        allow(account).to receive(:support_v2?).and_return(true)
        allow(Theme::SupportV2Controller).to receive(:new).and_return(support_v2_controller)
        allow(support_v2_controller).to receive(:request=)
        allow(support_v2_controller).to receive(:response=)
        allow(support_v2_controller).to receive(:process)
        allow(support_v2_controller).to receive(:send).with(:cache_key).and_return(cache_key)
        allow(portal).to receive_message_chain(:current_version, :updated_at, :to_i).and_return(12345)
        allow(portal).to receive_message_chain(:template, :updated_at, :to_i).and_return(67890)
      end

      context 'when portal is a designer portal' do
        before do
          allow(portal).to receive(:portal_designer?).and_return(true)
        end

        it 'uses current_version updated_at for version' do
          expect(ActionDispatch::TestRequest).to receive(:create).with(
            hash_including('QUERY_STRING' => "v=#{portal_app_cache_version}12345")
          ).and_return(test_request)
          described_class.process_per_tenant(account, args)
        end
      end

      context 'when portal is not a designer portal' do
        before do
          allow(portal).to receive(:portal_designer?).and_return(false)
        end

        it 'uses template updated_at for version' do
          expect(ActionDispatch::TestRequest).to receive(:create).with(
            hash_including('QUERY_STRING' => "v=#{portal_app_cache_version}67890")
          ).and_return(test_request)
          described_class.process_per_tenant(account, args)
        end
      end

      context 'when portal is main portal' do
        before do
          allow(portal).to receive(:main_portal?).and_return(true)
        end

        it 'uses account full domain for HTTP_HOST' do
          expect(ActionDispatch::TestRequest).to receive(:create).with(
            hash_including('HTTP_HOST' => 'test.freshservice.com')
          ).and_return(test_request)
          described_class.process_per_tenant(account, args)
        end
      end

      context 'when portal is not main portal' do
        before do
          allow(portal).to receive(:main_portal?).and_return(false)
        end

        context 'when portal_url is present' do
          before do
            allow(portal).to receive(:portal_url).and_return('portal.freshservice.com')
          end

          it 'uses portal url for HTTP_HOST' do
            expect(ActionDispatch::TestRequest).to receive(:create).with(
              hash_including('HTTP_HOST' => 'portal.freshservice.com')
            ).and_return(test_request)
            described_class.process_per_tenant(account, args)
          end
        end
      end
    end

    context 'when account uses regular support' do
      before do
        allow(account).to receive(:support_v2?).and_return(false)
        allow(Theme::SupportController).to receive(:new).and_return(support_controller)
        allow(support_controller).to receive(:request=)
        allow(support_controller).to receive(:response=)
        allow(support_controller).to receive(:process)
        allow(support_controller).to receive(:send).with(:cache_key).and_return(cache_key)
        allow(portal).to receive_message_chain(:template, :updated_at, :to_i).and_return(12345)
      end

      it 'processes the account with support controller' do
        expect do
          described_class.process_per_tenant(account, args)
        end.not_to raise_error
        expect(support_controller).to have_received(:process).with(:index)
      end
    end

    context 'when DB bottleneck error occurs' do
      before do
        allow(Sharding).to receive(:run_on_replica).and_raise(InfraAlertProcessor::DbBottleneckError)
        allow(NewRelic::Agent).to receive(:notice_error)
      end

      it 'handles the error and notifies NewRelic' do
        described_class.process_per_tenant(account, args)

        expect(NewRelic::Agent).to have_received(:notice_error).with(
          InfraAlertProcessor::DbBottleneckError,
          description: "Skipping app cache update for Shard - #{shard_name} due to db replication lag "
        )
      end
    end
  end
end
