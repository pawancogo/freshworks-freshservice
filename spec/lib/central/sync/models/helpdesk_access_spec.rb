# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::HelpdeskAccess do
  include SolutionsHelper
  include ResyncHelper
  include GroupHelper

  describe '#sync' do
    before do
      @agent = add_new_user(@account).make_current
      group = create_group_with_agents(@account, {:agent_list => [@agent.id]})
      category = create_category( {name: unique_solution_category_name('central_sync_hd_access'), description: "#{Faker::Lorem.sentence(word_count: 3)}",
                                             is_default: false} )
      @folder = create_folder(visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups], category_id: category.id,
                                               group_folder_attributes: { "group_ids" => ["#{group.id}"], "access_type"=> Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups] })
      @helpdesk_access = @folder.reload.group_folder
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'helpdesk_access_sync' }
      let(:entity) { @helpdesk_access }
    end

    it 'should helpdesk_access sync status to error if sync failed' do
      job_id = '123a-321e'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'helpdesk_access'}).persist
      params = {job_id: job_id, model: 'helpdesk_access', meta: 'testing_meta', display_id: [123], pipeline: 'central'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end
  end
end
