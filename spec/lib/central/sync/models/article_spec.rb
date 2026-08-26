# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::Article do
  include SolutionsHelper
  include ResyncHelper

  describe '#sync' do
    before do
      @user = add_new_user(@account).make_current
      @category = create_category( {name: unique_solution_category_name('central_sync_article'), description: "#{Faker::Lorem.sentence(word_count: 3)}",
                                             is_default: false} )
      @folder = create_folder( {name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}",
                                visibility: 1, category_id: @category.id } )
      @article = create_article(
        { title: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}",
          folder_id: @folder.id, status: "2", art_type: "1" })
      @article.reload
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'article_sync' }
      let(:entity) { @article }
    end

    it 'should push data to central and sync status should be completed using id' do
      job_id = '123a-321a'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'article'}).persist
      expect_any_instance_of(Solution::Article).to receive(:collect_properties_v2).with({payload_type: 'article_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Solution::Article).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'article', meta: 'testing_meta', id: [@article.id], status: 'published', pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = '123a-321c'
      update_time(@article)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'article'}).persist
      expect_any_instance_of(Solution::Article).to receive(:collect_properties_v2).with({payload_type: 'article_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Solution::Article).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'article', meta: 'testing_meta', created_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = '123a-321d'
      update_time(@article)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'article'}).persist
      expect_any_instance_of(Solution::Article).to receive(:collect_properties_v2).with({payload_type: 'article_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Solution::Article).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'article', meta: 'testing_meta', updated_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should article sync status to error if sync failed' do
      job_id = '123a-321e'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'article'}).persist
      params = {job_id: job_id, model: 'article', meta: 'testing_meta', display_id: [123], pipeline: 'central'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end
  end
end
