# frozen_string_literal: true
require 'rails_helper'
require 'sidekiq/testing'

RSpec.describe InstanceManagement::MicroserviceCloneTimeoutWorker, type: :worker, instance_management: true do

  before_all do
    @service_rec = InstanceService.find_or_initialize_by(name: 'test_service', host_url: 'test_service.freshservice.com/instance-management/sdk')
    @service_rec.save!
    @monolithic_service_rec = InstanceService.find_or_initialize_by(name: 'Freshservice', host_url: 'mainservice.freshservice.com/instance-management/sdk')
    @monolithic_service_rec.save!
  end

  after(:all) do
    @service_rec.destroy
  end

  before do
    additional_data = { 'microservices_meta' => { @service_rec.id.to_s => { 'status' => InstanceManagement::InternalInstanceConfig::Constants::STATUS[:CONFIGURATION_SYNC_STARTED] } } }
    @config_set = InstanceManagement::ConfigSet.new(id: 1, account_id: Account.current.id, source_account_id: account.id, target_account_id: 100,
                                                    name: 'sample config_set', workspace_id: 1, operation_type: :export_set, status: :in_progress, additional_data: additional_data)

    config_sets = [@config_set]
    acr = instance_double(ActiveRecord::Relation)
    allow(InstanceManagement::ConfigSet).to receive(:where).with(operation_type: :export_set, status: [InstanceManagement::ConfigSet.statuses[:in_progress], InstanceManagement::ConfigSet.statuses[:initiated]]).and_return(acr)
    allow(acr).to receive(:where).with('source_account_id IS NOT NULL AND target_account_id IS NOT NULL AND source_instance_id IS NOT NULL AND target_instance_id IS NOT NULL')
                                 .and_return(config_sets)
    allow(config_sets).to receive(:find_each).and_yield(@config_set)
    allow_any_instance_of(described_class).to receive(:check_and_trigger_import)
    allow(@config_set).to receive(:save!).and_return(true)
  end

  describe '#timed_out? for configuration' do
    let(:job) { described_class.new }

    context 'when last activity time is not in Redis' do
      it 'returns true' do
        last_activity_time = (Time.zone.now.utc - 3.hours).to_i
        allow(job).to receive(:get_last_activity_time).and_return(last_activity_time)
        expect(job.send(:timed_out?, @config_set, @service_rec.id.to_s, InstanceManagement::InternalInstanceConfig::Constants::CLONE_TYPES[:CONFIGURATION_META])).to be true
      end
    end

    context 'when last activity was more than timeout duration' do
      it 'returns true' do
        last_activity_time = (Time.zone.now.utc - 3.hours).to_i
        allow(job).to receive(:get_last_activity_time).and_return(last_activity_time)
        expect(job.send(:timed_out?, @config_set, @service_rec.id.to_s, InstanceManagement::InternalInstanceConfig::Constants::CLONE_TYPES[:CONFIGURATION_META])).to be true
      end

      it 'returns true if key is not present in redis' do
        allow(BaseRedis).to receive(:get_value_from_hash_key).and_return(nil)
        expect(job.send(:timed_out?, @config_set, @service_rec.id.to_s, InstanceManagement::InternalInstanceConfig::Constants::CLONE_TYPES[:CONFIGURATION_META])).to be true
      end
    end

    context 'when last activity is within timeout duration' do
      it 'returns false' do
        last_activity_time = (Time.zone.now.utc - 15.minutes).to_i
        allow(job).to receive(:get_last_activity_time).and_return(last_activity_time)
        expect(job.send(:timed_out?, @config_set, @service_rec.id.to_s, InstanceManagement::InternalInstanceConfig::Constants::CLONE_TYPES[:CONFIGURATION_META])).to be false
      end
    end
  end

  describe '#timed_out? for data' do
    let(:job) { described_class.new }

    context 'when last activity time is not in Redis' do
      it 'returns true' do
        last_activity_time = (Time.zone.now.utc - 3.hours).to_i
        allow(job).to receive(:get_last_activity_time).and_return(last_activity_time)
        expect(job.send(:timed_out?, @config_set, @service_rec.id.to_s, InstanceManagement::InternalInstanceConfig::Constants::CLONE_TYPES[:CONFIGURATION_DATA])).to be true
      end
    end

    context 'when last activity was more than timeout duration' do
      it 'returns true' do
        last_activity_time = (Time.zone.now.utc - 3.hours).to_i
        allow(job).to receive(:get_last_activity_time).and_return(last_activity_time)
        expect(job.send(:timed_out?, @config_set, @service_rec.id.to_s, InstanceManagement::InternalInstanceConfig::Constants::CLONE_TYPES[:CONFIGURATION_DATA])).to be true
      end

      it 'returns true if key is not present in redis' do
        allow(BaseRedis).to receive(:get_value_from_hash_key).and_return(nil)
        expect(job.send(:timed_out?, @config_set, @service_rec.id.to_s, InstanceManagement::InternalInstanceConfig::Constants::CLONE_TYPES[:CONFIGURATION_DATA])).to be true
      end
    end

    context 'when last activity is within timeout duration' do
      it 'returns false' do
        last_activity_time = (Time.zone.now.utc - 15.minutes).to_i
        allow(job).to receive(:get_last_activity_time).and_return(last_activity_time)
        expect(job.send(:timed_out?, @config_set, @service_rec.id.to_s, InstanceManagement::InternalInstanceConfig::Constants::CLONE_TYPES[:CONFIGURATION_DATA])).to be false
      end
    end
  end

end
