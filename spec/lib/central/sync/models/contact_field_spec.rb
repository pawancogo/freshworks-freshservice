
# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::ContactField do
  include Itil::ItilModuleHelper
  include ContactFieldsHelper

  describe '#sync' do
    before_all do
      @cf_org = create_contact_field(cf_params({ type: 'text', field_type: 'custom_text', label:'Org details', editable_in_signup: 'true'}))
    end

    it 'should push data to central and sync status should be completed using id' do
      job_id = '123a-321b'
      params = {job_id: job_id, model: 'contact_field', meta: 'testing_meta', id: [@cf_org.id], pipeline: 'all'}
      check_complete_status(job_id, params)
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = '123a-321c'
      params = {job_id: job_id, model: 'contact_field', meta: 'testing_meta', pipeline: 'all', created_at: {start: Time.zone.now.strftime('%d-%m-%Y'), end: (Time.zone.now + 1.day).strftime('%d-%m-%Y')}.with_indifferent_access}
      check_complete_status(job_id, params)
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = '123a-321d'
      params = {job_id: job_id, model: 'contact_field', meta: 'testing_meta', pipeline: 'all', updated_at: {start: Time.zone.now.strftime('%d-%m-%Y'), end: (Time.zone.now + 1.day).strftime('%d-%m-%Y')}.with_indifferent_access}
      check_complete_status(job_id, params)
    end

    it 'should change sync status to error if sync failed' do
      job_id = '123a-321e'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'contact_field'}).persist
      params = {job_id: job_id, model: 'contact_field', meta: 'testing_meta', display_id: [123], pipeline: 'all'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end

    it 'should not push data to central if default field is synced', :sidekiq_testing_disable do
      Sidekiq::Queue.new('heavyjob_low').clear
      default_field = current_account.contact_form.default_contact_fields.first
      job_id = '123a-321b'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'contact_field'}).persist
      params = {job_id: job_id, model: 'contact_field', meta: 'testing_meta', id: [default_field.id], pipeline: 'all'}
      described_class.new(params).sync
      expect(Sidekiq::Queue.new('heavyjob_low').size).to be_eql(0)
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    def check_complete_status(job_id, params)
      Central::SyncStatus.new({ job_id: job_id, account_id: @account.id, entity: 'contact_field' }).persist
      expect_any_instance_of(ContactField).to receive(:collect_properties_v2).with({payload_type: 'contact_field_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(ContactField).to receive(:push_to_central_v2).at_least(:once)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end
  end

end
