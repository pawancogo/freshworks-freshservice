# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::ApplicationInstallation do
  include Cmdb::CmdbTestHelper
  include ResyncHelper

  describe '#sync' do

    before_all do
      create_cmdb_application_form
      @ci_type = create_ci_type
      @config_item = create_config_item({ci_type_id: @ci_type.id})
      @application = create_cmdb_application
      @application_installation = @application.application_installations.create(config_item_id: @config_item.id)
    end

    it 'should push data to central and sync status should be completed using id' do
      job_id = '984ven-3478'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'application_installation'}).persist
      params = {job_id: job_id, model: 'application_installation', meta: 'testing_meta', id: [@application_installation.id], pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using application id' do
      job_id = '984vin-3434'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'application_installation'}).persist
      params = {job_id: job_id, model: 'application_installation', meta: 'testing_meta', application_id: [@application_installation.application_id], pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using config_item id' do
      job_id = '984vin-3434'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'application_installation'}).persist
      params = {job_id: job_id, model: 'application_installation', meta: 'testing_meta', config_item_id: [@application_installation.config_item_id], pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = '983d-347s'
      @application_installation.created_at = Time.zone.now + 11.days
      @application_installation.config_item_id = 3
      @application_installation.save!
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'application_installation'}).persist
      params = {job_id: job_id, model: 'application_installation', meta: 'testing_meta', created_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = '9843d-347r'
      update_time(@application_installation)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'application_installation'}).persist
      params = {job_id: job_id, model: 'application_installation', meta: 'testing_meta', updated_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should change sync status to error if sync failed' do
      job_id = '9849n-347g'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'time_sheet'}).persist
      params = {job_id: job_id, model: 'application_installation', meta: 'testing_meta', display_id: [123], pipeline: 'central'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end
  end
end
