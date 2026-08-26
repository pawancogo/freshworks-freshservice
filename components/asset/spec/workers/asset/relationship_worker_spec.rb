# frozen_string_literal: true
require_relative '../../spec_helper'

describe Asset::RelationshipWorker do
  include AsyncApiJobsHelper

  before_all do
    @relationship_type = @account.relationship_types.create({forward_relationship:Faker::Name.name, backward_relationship:Faker::Name.name})
    ws_info = {
      workspace_info: [
        {
          workspace_id: Workspace.primary_workspace_display_id, observer_of: [], member_of: [],
          roles: [
            { role_id: @account.roles.find_by(name: 'IT Agent')&.id }
          ]
        }
      ],
    }
    @current_user = add_test_esm_agent(@account, ws_info)
  end

  before do
    @account.reload
    @request_id = SecureRandom.uuid
    ci_type = @account.ci_types.first
    @asset1 = @account.config_items.create(name: Faker::Name.name, ci_type_id: ci_type.id, roots_ref_id: ci_type.ref_id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    @asset2 = @account.config_items.create(name: Faker::Name.name, ci_type_id: ci_type.id, roots_ref_id: ci_type.ref_id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    @asset3 = @account.config_items.create(name: Faker::Name.name, ci_type_id: ci_type.id, roots_ref_id: ci_type.ref_id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
  end

  it 'should return success when every relationship creation succeeds' do
    request = {
      "current_user_id": @current_user.id,
      "relationships": [
        {
          "relationship_type_id": @relationship_type.id,
          "primary_id": @asset1.display_id,
          "primary_type": 'asset',
          "secondary_id": @asset2.display_id,
          "secondary_type": 'asset'
        },
        {
          "relationship_type_id": @relationship_type.id,
          "primary_id": @asset1.display_id,
          "primary_type": 'asset',
          "secondary_id": @asset3.display_id,
          "secondary_type": 'asset'
        }
      ]
    }.to_json
    allow(CloudAdapter::Storage).to receive(:read).and_return(request)
    allow(CloudAdapter::Storage).to receive(:store)
    Asset::RelationshipWorker.new.perform({ 'request_id' => @request_id, 'action' => 'create_relationships'})
    job_details = job_details_from_redis(Account.current.id, @request_id)
    expect(job_details['status_id']).to be_eql(AsyncApiJobsHelper::ASYNC_API_JOB_STATUSES['SUCCESS'].to_s)
  end

  it 'should return success when every relationship creation succeeds via channel API' do
    request = {
      "current_user_id": @current_user.id,
      "relationships": [
        {
          "relationship_type_id": @relationship_type.id,
          "primary_id": @asset1.display_id,
          "primary_type": 'asset',
          "secondary_id": @asset2.display_id,
          "secondary_type": 'asset'
        },
        {
          "relationship_type_id": @relationship_type.id,
          "primary_id": @asset1.display_id,
          "primary_type": 'asset',
          "secondary_id": @asset3.display_id,
          "secondary_type": 'asset'
        }
      ],
      'channel': true
    }.to_json
    allow(CloudAdapter::Storage).to receive(:read).and_return(request)
    allow(CloudAdapter::Storage).to receive(:store)
    Asset::RelationshipWorker.new.perform({ 'request_id' => @request_id, 'action' => 'create_relationships'})
    job_details = job_details_from_redis(Account.current.id, @request_id)
    expect(job_details['status_id']).to be_eql(AsyncApiJobsHelper::ASYNC_API_JOB_STATUSES['SUCCESS'].to_s)
  end

  it 'should return partial when only some relationship creation succeeds' do
    request = {
      "current_user_id": @current_user.id,
      "relationships": [
        {
          "relationship_type_id": @relationship_type.id,
          "primary_id": @asset1.display_id,
          "primary_type": 'asset',
          "secondary_id": @asset2.display_id,
          "secondary_type": 'asset'
        },
        {
          "relationship_type_id": @relationship_type.id,
          "primary_id": @asset1.display_id,
          "primary_type": 'asset',
          "secondary_id": @asset2.display_id,
          "secondary_type": 'asset'
        }
      ]
    }.to_json
    allow(CloudAdapter::Storage).to receive(:read).and_return(request)
    allow(CloudAdapter::Storage).to receive(:store)
    Asset::RelationshipWorker.new.perform({ 'request_id' => @request_id, 'action' => 'create_relationships'})
    job_details = job_details_from_redis(Account.current.id, @request_id)
    expect(job_details['status_id']).to be_eql(AsyncApiJobsHelper::ASYNC_API_JOB_STATUSES['PARTIAL'].to_s)
  end

  it 'should return failed when none of the relationship creation succeeds' do
    request = {
      "current_user_id": @current_user.id,
      "relationships": [
        {
          "relationship_type_id": @relationship_type.id,
          "primary_id": @asset1.display_id,
          "primary_type": 'asset'
        },
        {
          "primary_id": @asset1.display_id,
          "primary_type": 'asset',
          "secondary_id": @asset2.display_id,
          "secondary_type": 'asset'
        }
      ]
    }.to_json
    allow(CloudAdapter::Storage).to receive(:read).and_return(request)
    allow(CloudAdapter::Storage).to receive(:store)
    Asset::RelationshipWorker.new.perform({ 'request_id' => @request_id, 'action' => 'create_relationships'})
    job_details = job_details_from_redis(Account.current.id, @request_id)
    expect(job_details['status_id']).to be_eql(AsyncApiJobsHelper::ASYNC_API_JOB_STATUSES['FAILED'].to_s)
  end

end
