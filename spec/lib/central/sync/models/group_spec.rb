
# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::Group do
  include Itil::ItilModuleHelper
  include GroupHelper
  include ResyncHelper

  describe '#sync' do
    before do
      @group = create_group(@account)
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'group_sync' }
      let(:entity) { @group }
    end
    it 'should push data to central and sync status should be completed using id' do
      job_id = '123a-321b'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'group'}).persist
      expect_any_instance_of(Group).to receive(:collect_properties_v2).with({payload_type: 'group_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Group).to receive(:push_to_central_v2).once
      params = {job_id: job_id, model: 'group', meta: 'testing_meta', id: [@group.id], pipeline: 'all'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = '123a-321c'
      update_time(@group)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'group'}).persist
      expect_any_instance_of(Group).to receive(:collect_properties_v2).with({payload_type: 'group_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Group).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'group', meta: 'testing_meta', pipeline: 'all', created_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = '123a-321d'
      update_time(@group)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'group'}).persist
      expect_any_instance_of(Group).to receive(:collect_properties_v2).with({payload_type: 'group_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Group).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'group', meta: 'testing_meta', pipeline: 'all', updated_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should change sync status to error if sync failed' do
      job_id = '123a-321e'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'group'}).persist
      params = {job_id: job_id, model: 'group', meta: 'testing_meta', display_id: [123], pipeline: 'all'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end

    describe 'when agent auto assignment is toggled off' do

      before(:each) do
        @group = create_group(@account)
        @user = @account.agents.last.user
      end

      it 'should not deactivate widgets other than agent availablility widget' do
        @account.dashboard_widgets.create(widget_type:  Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["barchart"], grid_config:  { x: 0, y: 0, height: 2, width: 2 }, name: "abc", dashboard_id: 1, filter_id: 1, config_data: {group: @group.id.to_s}, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other])
        Sidekiq::Testing.inline! do
          Dashboard::Updater::FilterLevel.perform_async( {group: @group.id, current_user_id: @user.id, filter_id: 1,
             module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other]})
          expect(@account.dashboard_widgets.first.active).to eq(true)
        end
      end

      it 'should return deactivate agent availablility widget' do
        @account.dashboard_widgets.create(widget_type: Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["agent_availability"], grid_config:  { x: 0, y: 0, height: 2, width: 2 }, name: "cdf", dashboard_id: 2, filter_id: 1, config_data: {group: @group.id.to_s}, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other])
        Sidekiq::Testing.inline! do
          Dashboard::Updater::FilterLevel.perform_async( {group: @group.id, current_user_id: @user.id, filter_id: 1,
             module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other]})
          expect(@account.dashboard_widgets.first.active).to eq(false)
        end
      end

      it 'should  deactivate widgets when group is deleted' do
        @account.dashboard_widgets.create(widget_type:  Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["barchart"], grid_config:  { x: 0, y: 0, height: 2, width: 2 }, name: "abc", dashboard_id: 1, filter_id: 1, config_data: {group: @group.id.to_s}, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other])
        Sidekiq::Testing.inline! do
          Dashboard::Updater::FilterLevel.perform_async( {group: @group.id, current_user_id: @user.id, filter_id: 1,
             module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other], deleted: true})
          expect(@account.dashboard_widgets.first.active).to eq(false)
        end
      end

    end
  end
end
