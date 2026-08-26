# frozen_string_literal: true

require 'spec_helper'

describe Fdadmin::AppCacheUpdateMigrationController, type: :controller do
  Fdadmin::AppCacheUpdateMigrationController.skip_before_action :check_freshops_subdomain, :verify_signature

  before do
    @request.host = "#{AppConfig[:non_live_supreme_endpoint][PodConfig['CURRENT_POD']]}.#{AppConfig['base_domain'][Rails.env]}"
  end

  let(:portal_app_cache_version) { Portal::APP_CACHE_VERSION }
  let(:plan_ids) { %w[12 13] }
  let(:params) { { name_prefix: 'fdadmin_', path_prefix: nil, automation: true, plan_ids: plan_ids } }
  let(:migration_args) do
    {
      klass: 'AppCacheUpdateWorker',
      set_queue: :adhoc_backend_migration,
      retry: 0,
      raise_exception: true
    }
  end

  let(:do_post) { post :update_cache_migration, params: params }

  before do
    allow(Portal).to receive(:APP_CACHE_VERSION).and_return(portal_app_cache_version)
    allow(MigrationTemplates).to receive(:process)
    allow(BaseRedis).to receive(:set_key_with_expiry)
    allow(Rails.logger).to receive(:error)
  end

  describe '#update_cache_migration' do
    context 'when all plan_ids are unlocked' do
      before do
        plan_ids.each do |id|
          allow(BaseRedis).to receive(:key_exists?).with("#{portal_app_cache_version}_#{id}_lock").and_return(false)
        end
      end

      it 'processes all plan_ids and returns success messages' do
        do_post

        plan_ids.each do |id|
          expect(MigrationTemplates).to have_received(:process).with(
            'job_for_all_shards',
            migration_args.merge(plan_id: id)
          )
          expect(BaseRedis).to have_received(:set_key_with_expiry).with("#{portal_app_cache_version}_#{id}_lock", 7.days, true)
        end

        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)).to eq({
          'messages' => plan_ids.map { |id| "Jobs for app cache were enqueued for plan id #{id}" }
        })
      end
    end

    context 'when all plan_ids are locked' do
      before do
        plan_ids.each do |id|
          allow(BaseRedis).to receive(:key_exists?).with("#{portal_app_cache_version}_#{id}_lock").and_return(true)
        end
      end

      it 'does not process any plan_id and returns locked messages' do
        do_post

        expect(MigrationTemplates).not_to have_received(:process)
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)).to eq({
          'messages' => plan_ids.map { |id| "This version of portal for the plan id #{id} is already cached" }
        })
      end
    end

    context 'when some plan_ids are locked' do
      before do
        allow(BaseRedis).to receive(:key_exists?).with("#{portal_app_cache_version}_12_lock").and_return(true)
        allow(BaseRedis).to receive(:key_exists?).with("#{portal_app_cache_version}_13_lock").and_return(false)
      end

      it 'processes only unlocked ones and returns mixed messages' do
        do_post

        expect(MigrationTemplates).to have_received(:process).with(
          'job_for_all_shards',
          migration_args.merge(plan_id: '13')
        )
        expect(MigrationTemplates).not_to have_received(:process).with(
          'job_for_all_shards',
          migration_args.merge(plan_id: '12')
        )

        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)).to eq({
          'messages' => [
            'This version of portal for the plan id 12 is already cached',
            'Jobs for app cache were enqueued for plan id 13'
          ]
        })
      end
    end

    context 'when an exception is raised during processing' do
      let(:error_message) { 'Test error' }
      let(:error_backtrace) { ['line 1', 'line 2'] }

      before do
        allow(BaseRedis).to receive(:key_exists?).and_return(false)
        allow(MigrationTemplates).to receive(:process).and_raise(StandardError.new(error_message))
        allow_any_instance_of(StandardError).to receive(:backtrace).and_return(error_backtrace)
      end

      it 'logs the error' do
        do_post

        expect(Rails.logger).to have_received(:error).with(
          "Error while enqueing jobs: \n#{error_message}\n#{error_backtrace.join("\n")}"
        )

        expect(response).to have_http_status(:internal_server_error)
        expect(JSON.parse(response.body)).to eq({ 'error' => 'Failed to enqueue app cache jobs' })
      end
    end
  end
end
