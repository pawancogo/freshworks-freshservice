# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::Folder do
  include SolutionsHelper
  include ResyncHelper

  describe '#sync' do
    before do
      @user = add_new_user(@account).make_current
      @category = create_category( {name: unique_solution_category_name('central_sync_folder'), description: "#{Faker::Lorem.sentence(word_count: 3)}",
                                             is_default: false} )
      @folder = create_folder( { name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", category_id: @category.id } )
      @folder.reload
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'folder_sync' }
      let(:entity) { @folder }
    end

    it 'should push data to central and sync should be completed using id' do
      job_id = '123a-321a'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'folder'}).persist
      expect_any_instance_of(Solution::Folder).to receive(:collect_properties_v2).with({payload_type: 'folder_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Solution::Folder).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'folder', meta: 'testing_meta', id: [@folder.id], pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should folder sync status to error if sync failed' do
      job_id = '123a-321e'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'folder'}).persist
      params = {job_id: job_id, model: 'folder', meta: 'testing_meta', display_id: [123], pipeline: 'central'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end
  end
  describe '#visible_to_departments?' do
    before do
      @user = add_new_user(@account).make_current
      @category = create_category( {name: unique_solution_category_name('central_sync_folder'), description: "#{Faker::Lorem.sentence(word_count: 3)}",
                                             is_default: false} )
      @folder = create_folder( { name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", category_id: @category.id } )
      @folder.reload
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'folder_sync' }
      let(:entity) { @folder }
    end
    it 'returns true if root folder visibility is departments' do
      allow(@folder).to receive_message_chain(:root_folder, :visibility).and_return(Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:departments])
      expect(@folder.visible_to_departments?).to be true
    end

    it 'returns false if root folder visibility is not departments' do
      allow(@folder).to receive_message_chain(:root_folder, :visibility).and_return(:other_visibility)
      expect(@folder.visible_to_departments?).to be false
    end
  end

  describe '#visible_to_groups?' do
    before do
      @user = add_new_user(@account).make_current
      @category = create_category( {name: unique_solution_category_name('central_sync_folder'), description: "#{Faker::Lorem.sentence(word_count: 3)}",
                                             is_default: false} )
      @folder = create_folder( { name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", category_id: @category.id } )
      @folder.reload
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'folder_sync' }
      let(:entity) { @folder }
    end
    it 'returns true if root folder visibility is groups' do
      allow(@folder).to receive_message_chain(:root_folder, :visibility).and_return(Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:groups])
      expect(@folder.visible_to_groups?).to be true
    end

    it 'returns true if root folder visibility is groups' do
      allow(@folder).to receive_message_chain(:root_folder, :visibility).and_return(Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:requester_groups])
      expect(@folder.visible_to_requester_groups?).to be true
    end

    it 'returns true if root folder visibility is groups' do
      allow(@folder).to receive_message_chain(:root_folder, :visibility).and_return(Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:workspaces])
      expect(@folder.visible_to_workspaces?).to be true
    end

    it 'returns false if root folder visibility is not groups' do
      allow(@folder).to receive_message_chain(:root_folder, :visibility).and_return(:other_visibility)
      expect(@folder.visible_to_groups?).to be false
    end
  end

  describe '#managing_groups' do
    context 'when managing_group_folder is not null' do
      it 'returns managing groups from the managing group folder' do
        managing_group_folder = instance_double(Helpdesk::Access, groups: [1, 2, 3])
        root_folder = instance_double(Solution::Folder, managing_group_folder: managing_group_folder)
        folder = create_folder( { name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", category_id: create_category.id } )
        allow(folder).to receive(:root_folder).and_return(root_folder)
        expect(folder.managing_groups).to eql([1, 2, 3])
      end
    end
    context 'when managing_group_folder is null' do
      it 'returns empty' do
        root_folder = instance_double(Solution::Folder, managing_group_folder: nil)
        folder = create_folder( { name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", category_id: create_category.id } )
        allow(folder).to receive(:root_folder).and_return(root_folder)
        expect(folder.managing_groups).to be_eql(nil)
      end
    end
  end

  describe '#managing_group_accesses' do
    context 'when managing_group_folder is not null' do
      it 'returns managing group accesses from the managing group folder' do
        managing_group_folder = instance_double(Helpdesk::Access, group_accesses: [1, 2, 3])
        root_folder = instance_double(Solution::Folder, managing_group_folder: managing_group_folder)
        folder = create_folder( { name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", category_id: create_category.id } )
        allow(folder).to receive(:root_folder).and_return(root_folder)
        expect(folder.managing_group_accesses).to eql([1, 2, 3])
      end
    end

    context 'when managing_group_folder is null' do
      it 'returns empty' do
        root_folder = instance_double(Solution::Folder, managing_group_folder: nil)
        folder = create_folder( { name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", category_id: create_category.id } )
        allow(folder).to receive(:root_folder).and_return(root_folder)
        expect(folder.managing_group_accesses).to be_eql(nil)
      end
    end
  end
  describe '#groups' do
    context 'when groups is not null' do
      it 'returns groups from the group_folder' do
        group_folder = instance_double(Helpdesk::Access, groups: [1, 2, 3])
        root_folder = instance_double(Solution::Folder, group_folder: group_folder)
        folder = create_folder( { name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", category_id: create_category.id } )
        allow(folder).to receive(:root_folder).and_return(root_folder)
        expect(folder.groups).to eql([1, 2, 3])
      end
    end
    context 'when group_folder is null' do
      it 'returns empty' do
        root_folder = instance_double(Solution::Folder, group_folder: nil)
        folder = create_folder( { name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", category_id: create_category.id } )
        allow(folder).to receive(:root_folder).and_return(root_folder)
        expect(folder.groups).to be_eql(nil)
      end
    end
  end
  describe '#requester_groups' do
    context 'when group_folder is not null' do
      it 'returns requester_groups' do
        group_folder = instance_double(Helpdesk::Access, requester_groups: [1, 2, 3])
        root_folder = instance_double(Solution::Folder, group_folder: group_folder)
        folder = create_folder( { name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", category_id: create_category.id } )
        allow(folder).to receive(:root_folder).and_return(root_folder)
        expect(folder.requester_groups).to eql([1, 2, 3])
      end
    end
    context 'when group_folder is null' do
      it 'returns empty' do
        root_folder = instance_double(Solution::Folder, group_folder: nil)
        folder = create_folder( { name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", category_id: create_category.id } )
        allow(folder).to receive(:root_folder).and_return(root_folder)
        expect(folder.requester_groups).to be_eql(nil)
      end
    end
  end
  describe '#requester_group_accesses' do
    context 'when group_folder is not null' do
      it 'returns requester_group_accesses' do
        group_folder = instance_double(Helpdesk::Access, requester_group_accesses: [1, 2, 3])
        root_folder = instance_double(Solution::Folder, group_folder: group_folder)
        folder = create_folder( { name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", category_id: create_category.id } )
        allow(folder).to receive(:root_folder).and_return(root_folder)
        expect(folder.requester_group_accesses).to eql([1, 2, 3])
      end
    end
    context 'when group_folder is null' do
      it 'returns empty' do
        root_folder = instance_double(Solution::Folder, group_folder: nil)
        folder = create_folder( { name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", category_id: create_category.id } )
        allow(folder).to receive(:root_folder).and_return(root_folder)
        expect(folder.requester_group_accesses).to be_eql(nil)
      end
    end
  end
  describe '#workspace_accesses' do
    context 'when group_folder is not null' do
      it 'returns workspace accesses from the group_folder' do
        group_folder = instance_double(Helpdesk::Access, workspace_accesses: [1, 2, 3])
        root_folder = instance_double(Solution::Folder, group_folder: group_folder)
        folder = create_folder( { name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", category_id: create_category.id } )
        allow(folder).to receive(:root_folder).and_return(root_folder)
        expect(folder.workspace_accesses).to eql([1, 2, 3])
      end
    end
    context 'when group_folder is null' do
      it 'returns empty' do
        root_folder = instance_double(Solution::Folder, group_folder: nil)
        folder = create_folder( { name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", category_id: create_category.id } )
        allow(folder).to receive(:root_folder).and_return(root_folder)
        expect(folder.workspace_accesses).to be_eql(nil)
      end
    end
  end
  describe '#workspaces' do
    context 'when group_folder is not null' do
      it 'returns workspaces' do
        group_folder = instance_double(Helpdesk::Access, workspaces: [1, 2, 3])
        root_folder = instance_double(Solution::Folder, group_folder: group_folder)
        folder = create_folder( { name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", category_id: create_category.id } )
        allow(folder).to receive(:root_folder).and_return(root_folder)
        expect(folder.workspaces).to eql([1, 2, 3])
      end
    end
    context 'when group_folder is null' do
      it 'returns empty' do
        root_folder = instance_double(Solution::Folder, group_folder: nil)
        folder = create_folder( { name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", category_id: create_category.id } )
        allow(folder).to receive(:root_folder).and_return(root_folder)
        expect(folder.workspaces).to be_eql(nil)
      end
    end
  end
  describe '#departments' do
    context 'when group_folder is not null' do
      it 'returns departments from the group folder' do
        group_folder = instance_double(Helpdesk::Access, departments: [1, 2, 3])
        root_folder = instance_double(Solution::Folder, group_folder: group_folder)
        folder = create_folder( { name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", category_id: create_category.id } )
        allow(folder).to receive(:root_folder).and_return(root_folder)
        expect(folder.departments).to eql([1, 2, 3])
      end
    end
    context 'when group_folder is null' do
      it 'returns empty' do
        root_folder = instance_double(Solution::Folder, group_folder: nil)
        folder = create_folder( { name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", category_id: create_category.id } )
        allow(folder).to receive(:root_folder).and_return(root_folder)
        expect(folder.departments).to be_eql(nil)
      end
    end
  end
  describe '#approvals_for_private_api' do
    context 'when aprroval_settings is not null' do
      it 'returns aprroval_settings' do
        user = add_new_user(@account).make_current
        folder = create_folder(category_id: create_category.id, approval_settings: {
          approver_ids: [user.id],
          approval_type: 1
        })
        expected_hash = { approval_type: 1, approver_ids: [{ id: user.id, name: "#{user.name}" }] }
        actual_hash = folder.approvals_for_private_api.deep_symbolize_keys
        expect(actual_hash).to eql(expected_hash)
      end
    end
    context 'when aprroval_settings is null' do
      it 'returns nil' do
        folder = create_folder( { name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}", category_id: create_category.id } )
        expect(folder.approvals_for_private_api).to be_eql(nil)
      end
    end
  end
end
