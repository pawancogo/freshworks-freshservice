# frozen_string_literal: true
require_relative '../../spec_helper'
describe Asset::AssetBulkDeleteApiWorker do
  include AsyncApiJobsHelper

  before_all do
    @current_user = @account.system_user_from_cache.make_current
  end

  before(:each) do
    @account.reload
    @request_id = SecureRandom.uuid
    ci_type = Cmdb::CiType.services
    @asset1 = @account.config_items.create(name: Faker::Name.name, ci_type_id: ci_type.id, roots_ref_id: ci_type.ref_id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    @asset2 = @account.config_items.create(name: Faker::Name.name, ci_type_id: ci_type.id, roots_ref_id: ci_type.ref_id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    @asset3 = @account.config_items.create(name: Faker::Name.name, ci_type_id: ci_type.id, roots_ref_id: ci_type.ref_id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    @ids = [@asset1.display_id, @asset2.display_id, @asset3.display_id]
  end

  it 'should return success when all assets are deleted' do
    request = {
      'current_user_id': @current_user.id,
      'asset_ids': @ids
    }.to_json
    allow(CloudAdapter::Storage).to receive(:read).and_return(request)
    allow(CloudAdapter::Storage).to receive(:store)
    Asset::AssetBulkDeleteApiWorker.new.perform({ request_id: @request_id, action: 'bulk_delete_assets' })
    job_details = job_details_from_redis(Account.current.id, @request_id)
    expect(job_details['status_id']).to be_eql(AsyncApiJobsHelper::ASYNC_API_JOB_STATUSES['SUCCESS'].to_s)
  end

  it 'should return partial when assets are partially deleted' do
    request = {
      'current_user_id': @current_user.id,
      'asset_ids': @ids << 'e'
    }.to_json
    allow(CloudAdapter::Storage).to receive(:read).and_return(request)
    allow(CloudAdapter::Storage).to receive(:store)
    Asset::AssetBulkDeleteApiWorker.new.perform({ request_id: @request_id, action: 'bulk_delete_assets' })
    job_details = job_details_from_redis(Account.current.id, @request_id)
    expect(job_details['status_id']).to be_eql(AsyncApiJobsHelper::ASYNC_API_JOB_STATUSES['PARTIAL'].to_s)
  end

  it 'should return failed when assets are failed to delete' do
    request = {
      'current_user_id': @current_user.id,
      'asset_ids': 'e'
    }.to_json
    allow(CloudAdapter::Storage).to receive(:read).and_return(request)
    allow(CloudAdapter::Storage).to receive(:store)
    Asset::AssetBulkDeleteApiWorker.new.perform({ request_id: @request_id, action: 'bulk_delete_assets' })
    job_details = job_details_from_redis(Account.current.id, @request_id)
    expect(job_details['status_id']).to be_eql(AsyncApiJobsHelper::ASYNC_API_JOB_STATUSES['FAILED'].to_s)
  end

  it 'should return failed when assets are failed to delete due to ActiveRecord errors' do
    request = {
      'current_user_id': @current_user.id,
      'asset_ids': [@ids.first]
    }.to_json
    allow(CloudAdapter::Storage).to receive(:read).and_return(request)
    allow(CloudAdapter::Storage).to receive(:store)
    allow_any_instance_of(Cmdb::ConfigItem).to receive(:update).and_return(false)
    Asset::AssetBulkDeleteApiWorker.new.perform({ request_id: @request_id, action: 'bulk_delete_assets' })
    job_details = job_details_from_redis(Account.current.id, @request_id)
    expect(job_details['status_id']).to be_eql(AsyncApiJobsHelper::ASYNC_API_JOB_STATUSES['FAILED'].to_s)
  end

end
