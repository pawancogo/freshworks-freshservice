# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Workers::AddRequesterToGroups do
  include Cmdb::CmdbTestHelper
  include UsersHelper
  include Itil::RequesterGroupHelper

  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
  end

  shared_examples 'requester_group_update' do
    it 'should add the matching requesters to group' do
      user1 = add_new_user(@account, {job_title: 'RG Engineer'})
      user2 = add_new_user(@account, {job_title: 'RG Engineer'})
      user3 = add_new_user(@account, {job_title: 'RG Engineer'})
      requester_group = create_requester_group(@account, {match_type: 'any', filters: [{"name": 'job_title', "operator": 'includes_any', "value": ['RG Engineer']}]})
      Workers::AddRequesterToGroups.new.perform({id: requester_group.id, source: 'requester_group_update', action: 'remove_and_add', current_user_id: @agent.id})
      requesters_mapped = requester_group.requester_group_mappings.pluck(:requester_id)
      expect(([user1.id, user2.id, user3.id] - requesters_mapped).size).to be(0)
    end

    it 'should update the users in requester group based on condition' do
      req_job_title1 = Faker::Name.name
      req_job_title2 = Faker::Name.name
      user1 = add_new_user(@account, {job_title: req_job_title1})
      user2 = add_new_user(@account, {job_title: req_job_title1})
      user3 = add_new_user(@account, {job_title: req_job_title2})
      user4 = add_new_user(@account, {job_title: req_job_title2})
      requester_group = create_requester_group(@account, {match_type: 'any', filters: [{"name": 'job_title', "operator": 'includes_any', "value": [req_job_title1]}]})
      Workers::AddRequesterToGroups.new.perform({id: requester_group.id, source: 'requester_group_update', action: 'remove_and_add', current_user_id: @agent.id})
      requesters_mapped = requester_group.requester_group_mappings.pluck(:requester_id)
      expect(([user1.id, user2.id] - requesters_mapped).size).to be(0)
      requester_group = @account.requester_groups.find(requester_group.id)
      requester_group.update(filter_data: {match_type: 'any', filters: [{"name": 'job_title', "operator": 'includes_any', "value": [req_job_title2]}]})
      Workers::AddRequesterToGroups.new.perform({id: requester_group.id, source: 'requester_group_update', action: 'remove_and_add', current_user_id: @agent.id})
      requesters_mapped = requester_group.requester_group_mappings.pluck(:requester_id)
      expect(([user3.id, user4.id] - requesters_mapped).size).to be(0)
    end
  end

  context 'when account is in ITSM mode' do
    describe '#requester_group_update' do
      include_examples 'requester_group_update'

      it 'should destroy the requester_group mapping if department user mapping is deleted' do
        dept = create_department
        dept.update(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        user1 = add_new_user(@account, {department_users_attributes: {department_id: dept.id }})
        user2 = add_new_user(@account, {department_users_attributes: {department_id: dept.id }})
        user_ids = [user1.id, user2.id]
        requester_group = create_requester_group(@account, {match_type: 'all', filters: [{"name": 'departments', "operator": 'includes_any', "value": [dept.id]}]})
        Workers::AddRequesterToGroups.new.perform({id: requester_group.id, source: 'requester_group_update', action: 'remove_and_add', current_user_id: @agent.id})
        requesters_mapped = requester_group.requester_group_mappings.pluck(:requester_id)
        expect((user_ids - requesters_mapped).size).to be(0)
        dept.destroy
        user1.department_users.reload
        user2.department_users.reload
        Workers::AddRequesterToGroups.new.perform({user_ids: user_ids, source: :department_destroy})
        requesters_mapped = requester_group.requester_group_mappings.pluck(:requester_id)
        expect(requesters_mapped.size).to be(0)
      end
    end
  end

  context 'when account is in MSP mode', account_mode: :msp do
    describe '#requester_group_update' do
      include_examples 'requester_group_update'

      it 'should destroy the requester_group mapping if department user mapping is deleted' do
        dept = create_department
        dept.update(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        user1 = add_new_user(@account, {department_users_attributes: {department_id: dept.id }})
        user2 = add_new_user(@account, {department_users_attributes: {department_id: dept.id }})
        user_ids = [user1.id, user2.id]
        requester_group = create_requester_group(@account, {match_type: 'all', filters: [{"name": 'departments', "operator": 'includes_any', "value": [dept.id]}]})
        Workers::AddRequesterToGroups.new.perform({id: requester_group.id, source: 'requester_group_update', action: 'remove_and_add', current_user_id: @agent.id})
        requesters_mapped = requester_group.requester_group_mappings.pluck(:requester_id)
        expect((user_ids - requesters_mapped).size).to be(0)
        dept.destroy
        user1.department_users.reload
        user2.department_users.reload
        Workers::AddRequesterToGroups.new.perform({user_ids: user_ids, source: :department_destroy})
        requesters_mapped = requester_group.requester_group_mappings.pluck(:requester_id)
        expect(requesters_mapped.size).to be(0)
      end

      it 'should add the matching requesters to group' do
        user1 = add_new_user(@account, { workspace_id: 1})
        user2 = add_new_user(@account, { workspace_id: 1})
        requester_group = create_requester_group(@account, {match_type: 'any', filters: [{"name": 'belongs_to_workspace_ids', "operator": 'includes_any', "value": ['1']}]})
        Workers::AddRequesterToGroups.new.perform({id: requester_group.id, source: 'requester_group_update', action: 'remove_and_add', current_user_id: @agent.id})
        requesters_mapped = requester_group.requester_group_mappings.pluck(:requester_id)
        expect(([user1.id, user2.id] - requesters_mapped).size).to be(0)
      end
    end
  end
end
