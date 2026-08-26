# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::ApplicationUser do
  include Cmdb::CmdbTestHelper
  include ResyncHelper

  describe '#sync' do

    before_all do
      create_cmdb_application_form
      @user_id = Account.current.users.first.id
      @application = create_cmdb_application
      Account.current.cmdb_application_users.where(user_id: @user_id).delete_all
      @application_user = @application.application_users.create({user_id: @user_id})
    end

    it 'should push data to central and sync status should be completed using id' do
      job_id = '984ven-3478'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'application_user'}).persist
      expect_any_instance_of(Cmdb::ApplicationUser).to receive(:collect_properties_v2).with({payload_type: 'application_user_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Cmdb::ApplicationUser).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'application_user', meta: 'testing_meta', id: [@application_user.id], pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using application_id' do
      job_id = '984ven-3478'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'application_user'}).persist
      expect_any_instance_of(Cmdb::ApplicationUser).to receive(:collect_properties_v2).with({payload_type: 'application_user_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Cmdb::ApplicationUser).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'application_user', meta: 'testing_meta', application_id: [@application_user.application_id], pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using user id' do
      job_id = '984vin-3434'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'application_user'}).persist
      expect_any_instance_of(Cmdb::ApplicationUser).to receive(:collect_properties_v2).with({payload_type: 'application_user_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Cmdb::ApplicationUser).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'application_user', meta: 'testing_meta', user_id: @user_id, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = '983d-347s'
      @application_user.created_at = Time.zone.now + 11.days
      @application_user.save!
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'application_user'}).persist
      expect_any_instance_of(Cmdb::ApplicationUser).to receive(:collect_properties_v2).with({payload_type: 'application_user_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Cmdb::ApplicationUser).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'application_user', meta: 'testing_meta', created_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = '9843d-347r'
      update_time(@application_user)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'application_user'}).persist
      expect_any_instance_of(Cmdb::ApplicationUser).to receive(:collect_properties_v2).with({payload_type: 'application_user_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Cmdb::ApplicationUser).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'application_user', meta: 'testing_meta', updated_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should change sync status to error if sync failed' do
      job_id = '9849n-347g'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'time_sheet'}).persist
      params = {job_id: job_id, model: 'application_user', meta: 'testing_meta', display_id: [123], pipeline: 'central'}
      instance = described_class.new(params)
      expect(instance).to receive(:process_records).and_raise(StandardError)
      instance.sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end
  end
end
