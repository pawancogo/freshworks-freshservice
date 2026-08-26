# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::TimeOffRequest, type: :unit do
  include ResyncHelper

  describe '#sync' do
    before do
      allow(LoadBalancedSidekiqWorker).to receive(:enqueue).and_return(true)
      @time_off_request = create_time_off_request
    end

    it_should_behave_like :Resync_models do
      let(:payload_type) { 'time_off_request_sync' }
      let(:entity) { @time_off_request }
    end

    it 'should push data to central and sync status should be completed using id' do
      job_id = '123a-321b'
      params = { job_id: job_id, model: 'time_off_request', meta: 'testing_meta', id: [@time_off_request.id], pipeline: 'all' }
      check_complete_status(job_id, params)
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = '123a-321c'
      update_time(@time_off_request)
      params = {
        job_id: job_id,
        model: 'time_off_request',
        meta: 'testing_meta',
        pipeline: 'all',
        created_at: {
          start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'),
          end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')
        }.with_indifferent_access
      }
      check_complete_status(job_id, params)
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = '123a-321d'
      update_time(@time_off_request)
      params = {
        job_id: job_id,
        model: 'time_off_request',
        meta: 'testing_meta',
        pipeline: 'all',
        updated_at: {
          start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'),
          end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')
        }.with_indifferent_access
      }
      check_complete_status(job_id, params)
    end

    it 'should change sync status to error if sync failed' do
      job_id = '123a-321e'
      Central::SyncStatus.new({ job_id: job_id, account_id: @account.id, entity: 'time_off_request' }).persist
      params = { job_id: job_id, model: 'time_off_request', meta: 'testing_meta', id: [123], pipeline: 'all' }
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end

    private

    def check_complete_status(job_id, params)
      Central::SyncStatus.new({ job_id: job_id, account_id: @account.id, entity: 'time_off_request' }).persist
      expect_any_instance_of(TimeOff::Request).to receive(:collect_properties_v2).with({ payload_type: 'time_off_request_sync', meta: 'testing_meta', re_sync: true }).at_least(:once)
      expect_any_instance_of(TimeOff::Request).to receive(:push_to_central_v2).at_least(:once)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    def create_time_off_request
      user = @agent
      TimeOff::Request.create!(
        start_date: Time.zone.now + 1.day,
        end_date: Time.zone.now + 5.days,
        user_id: user.id,
        requested_by_id: user.id
      )
    end
  end

  describe '#initialize' do
    it 'should initialize with id parameter' do
      args = { id: [1, 2, 3], job_id: 'test-job', model: 'time_off_request', meta: 'test' }
      instance = described_class.new(args)
      expect(instance.id).to eq([1, 2, 3])
    end

    it 'should call super with args' do
      args = { id: [1], job_id: 'test-job', model: 'time_off_request', meta: 'test' }
      expect_any_instance_of(Central::Sync::Models::Base).to receive(:initialize).with(args)
      described_class.new(args)
    end
  end

  describe 'FILTER_ATTRIBUTES' do
    it 'should have correct filter attributes configuration' do
      expected_filters = {
        between: {
          created_at: 'time_off_requests',
          updated_at: 'time_off_requests'
        },
        in: {
          id: 'time_off_requests'
        }
      }

      expect(described_class::FILTER_ATTRIBUTES).to eq(expected_filters)
    end
  end

  describe '#association' do
    it 'should return time_off_requests' do
      instance = described_class.new({})
      expect(instance.send(:association)).to eq(:time_off_requests)
    end
  end
end
