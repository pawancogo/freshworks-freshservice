# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::Source do
  include ResyncHelper

  shared_examples 'source' do |factory_name, source_class|
    describe "#sync for source_class - #{source_class}" do

      let(:model_sync_class) { "Central::Sync::Models::#{factory_name.to_s.classify}".constantize }

      before_all do
        @source = FactoryBot.build(factory_name, choice_id: 23, value: Time.zone.now.to_s)
        @source.save!
      end

      it 'should push data to central and sync status should be completed using id' do
        job_id = '123a-321b'
        params = { job_id: job_id, model: factory_name.to_s, meta: 'testing_meta', id: [@source.id], pipeline: 'central' }
        test_status_completed(job_id, params, factory_name, source_class, model_sync_class)
      end

      it 'should push data to central and sync status should be completed using choice_id' do
        job_id = '123a-321b'
        params = { job_id: job_id, model: factory_name.to_s, meta: 'testing_meta', choice_id: [@source.choice_id], pipeline: 'central' }
        test_status_completed(job_id, params, factory_name, source_class, model_sync_class)
      end

      it 'should push data to central and sync status should be completed using created_at time' do
        job_id = '123a-321c'
        @source.created_at = Time.zone.now + 11.days
        @source.save!
        params = { job_id: job_id, model: factory_name.to_s, meta: 'testing_meta', created_at: { start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y') }.with_indifferent_access, pipeline: 'central' }
        test_status_completed(job_id, params, factory_name, source_class, model_sync_class)
      end

      it 'should push data to central and sync status should be completed using updated_at time' do
        job_id = '123a-321d'
        update_time(@source)
        params = { job_id: job_id, model: factory_name.to_s, meta: 'testing_meta', updated_at: { start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y') }.with_indifferent_access, pipeline: 'central' }
        test_status_completed(job_id, params, factory_name, source_class, model_sync_class)
      end

      it 'should change sync status to error if sync failed' do
        job_id = '123a-321e'
        Central::SyncStatus.new({ job_id: job_id, account_id: @account.id, entity: factory_name.to_s }).persist
        params = { job_id: job_id, model: factory_name.to_s, meta: 'testing_meta', id: [123], pipeline: 'central' }
        allow_any_instance_of(model_sync_class).to receive(:process_records).and_raise(StandardError)
        model_sync_class.new(params).sync
        sync_status = Central::SyncStatus.fetch(job_id)
        expect(sync_status&.status).to eq('ERROR')
      end

      def test_status_completed(job_id, params, factory_name, source_class, model_sync_class)
        Central::SyncStatus.new({ job_id: job_id, account_id: @account.id, entity: factory_name.to_s }).persist
        expect_any_instance_of(source_class).to receive(:collect_properties_v2).with({ payload_type: "#{factory_name.to_s}_sync", meta: 'testing_meta', re_sync: true }).at_least(:once)
        expect_any_instance_of(source_class).to receive(:push_to_central_v2).at_least(:once)
        model_sync_class.new(params).sync
        sync_status = Central::SyncStatus.fetch(job_id)
        expect(sync_status&.status).to eq('COMPLETED')
      end
    end
  end

  include_examples 'source', :ticket_source, Helpdesk::TicketSource
  include_examples 'source', :application_source, Cmdb::ApplicationSource
  include_examples 'source', :application_user_source, Cmdb::ApplicationUserSource
end
