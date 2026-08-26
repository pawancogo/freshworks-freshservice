
# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::User do
  include Itil::ItilModuleHelper
  include ResyncHelper

  describe '#sync' do
    before do
      @user = add_new_user(@account)
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'user_sync' }
      let(:entity) { @user }
    end
    it 'should push data to central and sync status should be completed using id' do
      job_id = '123a-321b'
      params = {job_id: job_id, model: 'user', meta: 'testing_meta', id: [@user.id], pipeline: 'all'}
      check_complete_status(job_id, params)
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = '123a-321c'
      update_time(@user)
      params = {job_id: job_id, model: 'user', meta: 'testing_meta', pipeline: 'all', created_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access}
      check_complete_status(job_id, params)
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = '123a-321d'
      update_time(@user)
      params = {job_id: job_id, model: 'user', meta: 'testing_meta', pipeline: 'all', updated_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access}
      check_complete_status(job_id, params)
    end

    it 'should change sync status to error if sync failed' do
      job_id = '123a-321e'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'user'}).persist
      params = {job_id: job_id, model: 'user', meta: 'testing_meta', display_id: [123], pipeline: 'all'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end
    def check_complete_status(job_id, params)
      Central::SyncStatus.new({ job_id: job_id, account_id: @account.id, entity: 'user' }).persist
      expect_any_instance_of(User).to receive(:collect_properties_v2).with({ payload_type: 'user_sync', meta: 'testing_meta', re_sync: true }).at_least(:once)
      expect_any_instance_of(User).to receive(:push_to_central_v2).at_least(:once)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    context 'when USER_CENTRAL_PAYLOAD_NEW redis key is set' do
      it 'should not override collect_properties_v2 and push_to_central_v2 with out params in model' do
        BaseRedis.set_key(Redis::RedisKeys::USER_CENTRAL_PAYLOAD_NEW, true)
        result = @user.collect_properties_v2({ payload_type: 'user_sync', meta: {}, re_sync: true })
        expect(result).to be_an_instance_of(Hash)
        expect(result[:payload_type]).to be_eql('user_sync')
        push_result = @user.send(:push_to_central_v2, result)
        expect(push_result).to be_truthy
      ensure
        BaseRedis.remove_key(Redis::RedisKeys::USER_CENTRAL_PAYLOAD_NEW)
      end
    end
  end

end
