# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::Category do
  include SolutionsHelper
  include ResyncHelper

  describe '#sync' do
    before do
      @user = add_new_user(@account).make_current
      @category = create_category( {name: unique_solution_category_name('central_sync_category'), description: "#{Faker::Lorem.sentence(word_count: 3)}",
                                             is_default: false} )
      @category.reload
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'category_sync' }
      let(:entity) { @category }
    end

    it 'should push data to central and sync should be completed using id' do
      job_id = '123a-321a'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'category'}).persist
      expect_any_instance_of(Solution::Category).to receive(:collect_properties_v2).with({payload_type: 'category_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Solution::Category).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'category', meta: 'testing_meta', id: [@category.id], pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync should be completed using created_at time' do
      job_id = '123a-321c'
      update_time(@category)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'category'}).persist
      expect_any_instance_of(Solution::Category).to receive(:collect_properties_v2).with({payload_type: 'category_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Solution::Category).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'category', meta: 'testing_meta', created_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync should be completed using updated_at time' do
      job_id = '123a-321d'
      update_time(@category)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'category'}).persist
      expect_any_instance_of(Solution::Category).to receive(:collect_properties_v2).with({payload_type: 'category_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Solution::Category).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'category', meta: 'testing_meta', updated_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should category sync status to error if sync failed' do
      job_id = '123a-321e'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'category'}).persist
      params = {job_id: job_id, model: 'category', meta: 'testing_meta', display_id: [123], pipeline: 'central'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end
  end
end
