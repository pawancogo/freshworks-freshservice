# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('components/ams/spec/helpers/ams/configs_helper.rb'))

describe AlertManagementFeature do
  include Ams::ConfigsHelper

  context '#create', :sidekiq_testing_disable do
    it 'enqueues UpdateCitadel to add alert extra domains when feature is created' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        Config.clear_cache_for(:alert_management)
        save_alert_config
        @account.reload
        @account.features.alert_management.create
        citadel_jobs = Sidekiq::Worker.jobs.select { |j| j['class'] == 'UpdateCitadel' }
        expect(citadel_jobs.size).to eq(1)
        expect(citadel_jobs.first['args'].first).to include(
          'action' => 'update_account',
          'extra_domains_action' => 'add_alert_management_domains'
        )
        Config.destroy_alert_management!
      end
    end

    context 'without redis_key' do
      it 'should not AMS Account Updator' do
        Config.clear_cache_for(:alert_management)
        existing_jobs = Sidekiq::Queue.new('alert_management').size
        ams_feature = @account.features.alert_management.create
        ams_feature.run_callbacks(:commit)
        expect(Sidekiq::Queue.new('alert_management').size).to be_eql(existing_jobs)
        Config.destroy_alert_management!
      end
    end

    context 'with redis_key' do
      it 'should enqueue Updater with active state and removes data retention key' do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          Config.clear_cache_for(:alert_management)
          save_alert_config
          @account.reload
          @redis_key = Itil::RedisKeys::ALERT_MANAGEMENT_DATA_DROP
          BaseRedis.set_others_sorted_key(@redis_key, Time.zone.now.to_i, @account.id)
          @account.features.alert_management.create
          job = Ams::AccountUpdater.jobs[0]
          job['args'][0]&.delete('current_user_id')
          expect(job['args'][0]).to eq({ state: true }.deep_stringify_keys)
          expect(job['class']).to eq('Ams::AccountUpdater')
          expect(BaseRedis.sorted_key_exists(@redis_key, @account.id)).to be_falsey
          Config.destroy_alert_management!
        end
      end
    end
  end

  context '#destroy', :sidekiq_testing_disable do
    it 'should enqueue AMS Account Updater setting state to inactive' do
      Config.clear_cache_for(:alert_management)
      save_alert_config
      @account.features.alert_management.create
      @account.features.reload
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        ams_feature = @account.features.alert_management.destroy
        ams_feature.send(:clear_transaction_record_state)
        ams_feature.run_callbacks(:commit)
        job = Ams::AccountUpdater.jobs[0]
        job['args'][0]&.delete('current_user_id')
        expect(job['args'][0]).to eq({ state: false }.deep_stringify_keys)
        expect(job['class']).to eq('Ams::AccountUpdater')
        Config.destroy_alert_management!
      end
    end
  end

end
