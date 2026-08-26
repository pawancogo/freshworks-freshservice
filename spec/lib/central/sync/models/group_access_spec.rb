# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::GroupAccess do
  include SolutionsHelper
  include ResyncHelper
  include GroupHelper

  describe '#sync' do
    before do
      @agent = add_new_user(@account).make_current
      group = create_group_with_agents(@account, { agent_list: [@agent.id] })
      category = create_category( {name: unique_solution_category_name('central_sync_grp_access'), description: "#{Faker::Lorem.sentence(word_count: 3)}",
                                             is_default: false} )
      @folder = create_folder(visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups], category_id: category.id,
                                               group_folder_attributes: { "group_ids": ["#{group.id}"], "access_type": Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups] })
      @group_access = @folder.group_folder.group_accesses.first
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'group_access_sync' }
      let(:entity) { @group_access }
    end

    it 'should push data to central and sync should be completed' do
      job_id = '123a-321a'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'group_access'}).persist
      params = {job_id: job_id, model: 'group_access', meta: 'testing_meta', pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should category sync status to error if sync failed' do
      job_id = '123a-321e'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'group_access'}).persist
      params = {job_id: job_id, model: 'group_access', meta: 'testing_meta', display_id: [123], pipeline: 'central'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end
  end
end
