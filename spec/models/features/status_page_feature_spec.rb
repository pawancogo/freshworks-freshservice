# frozen_string_literal: true
require 'spec_helper'

describe StatusPageFeature do
  include WorkspacesHelper

  describe '#create' do
    describe '#seed_data' do
      before(:each) do
        status_page_feature = @account.features.status_page.destroy
        status_page_feature.run_callbacks(:commit)
        @account.clear_account_features_cache
        @account.reload
      end

      context 'when data drop key is present' do
        before(:each) do
          BaseRedis.set_others_sorted_key(Itil::RedisKeys::STATUS_PAGE_DATA_DROP, Time.zone.now.to_i, @account.id)
        end

        after(:each) do
          BaseRedis.remove_others_sorted_key(Itil::RedisKeys::STATUS_PAGE_DATA_DROP, @account.id)
        end

        context 'when account is ESM' do
          it 'seeds email templates when esm feature is enabled' do
            expect(SidekiqWorker).not_to receive(:enqueue).with(PopulateWorkspaceData, { account_id: @account.id, fixture_path: Workspace::WORKSPACE_PATHS, workspace_level_filter: ['10965w_status_page_email_notifications.rb'] })
          end
        end

        context 'when account is ESM' do
          it 'does not seed email templates when esm feature is enabled' do
            expect(SidekiqWorker).not_to receive(:enqueue).with(PopulateWorkspaceData, { account_id: @account.id, fixture_path: Workspace::WORKSPACE_PATHS, workspace_level_filter: %w[10965w_status_page_email_notifications.rb] })
            @account.features.status_page.create
          end
        end
      end

      context 'when data drop key is not present' do
        context 'when account is ESM' do
          before do
            allow_any_instance_of(StatusPageFeature).to receive(:push_to_central_v2?).and_return(false)
          end

          it 'seeds email templates' do
            expect(SidekiqWorker).to receive(:enqueue).with(PopulateWorkspaceData, { account_id: @account.id, fixture_path: Workspace::WORKSPACE_PATHS, workspace_level_filter: %w[10965w_status_page_email_notifications.rb] }).once
            @account.features.status_page.create
          end
        end
      end
    end

    describe '#seed_default_view' do
      before(:each) do
        status_page_feature = @account.features.status_page.destroy
        status_page_feature.run_callbacks(:commit)
        @account.clear_account_features_cache
        @account.reload
      end

      context 'when data drop key is present' do
        before(:each) do
          BaseRedis.set_others_sorted_key(Itil::RedisKeys::STATUS_PAGE_DATA_DROP, Time.zone.now.to_i, @account.id)
        end

        after(:each) do
          BaseRedis.remove_others_sorted_key(Itil::RedisKeys::STATUS_PAGE_DATA_DROP, @account.id)
        end

        it 'does not seed default filter views' do
          expect(SeedFu::PopulateSeed).not_to receive(:populate).with(Itil::FeatureConstants::FIXTURE_PATHS, ['1002_status_page_incident_filter_views.rb'])
          @account.features.status_page.create
        end
      end

      context 'when data drop key is not present' do
        before do
          allow_any_instance_of(StatusPageFeature).to receive(:push_to_central_v2?).and_return(false)
        end

        it 'seeds default filter views' do
          expect(SeedFu::PopulateSeed).to receive(:populate).with(Itil::FeatureConstants::FIXTURE_PATHS, ['1002_status_page_incident_filter_views.rb'])
          @account.features.status_page.create
        end
      end
    end

    context 'with redis_key' do
      it 'should remove data retention key' do
        @redis_key = Itil::RedisKeys::STATUS_PAGE_DATA_DROP
        BaseRedis.set_others_sorted_key(@redis_key, Time.zone.now.to_i, @account.id)
        status_page_feature = @account.features.status_page.create
        status_page_feature.run_callbacks(:commit)
        expect(BaseRedis.sorted_key_exists(@redis_key, @account.id)).to be_truthy
      end
    end
  end
end
