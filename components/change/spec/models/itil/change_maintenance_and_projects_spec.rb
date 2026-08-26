# frozen_string_literal: true
require_relative '../../spec_helper'
require 'sidekiq/testing'

describe Itil::Change, type: :model do
  include TicketHelper
  include Itil::ChangeHelper
  include Itil::AdminHelper
  include Itil::ItilModuleHelper
  include Itil::StatusHelper
  include StateFlowHelper
  include Change::ChangesTestHelper

  before_all do
    ActsAsTenant.current_tenant = @account
    @requester = add_new_user(@account)
  end

  describe '#changes_count_in_associated_maintenance_window' do
    let(:change) { create_change }

    it 'returns count minus 1 when change_window is present' do
      cw = instance_double(Itil::ChangeWindow)
      visible = double('visible_changes', count: 5)
      allow(cw).to receive(:visible_changes).and_return(visible)
      allow(change).to receive(:change_window).and_return(cw)

      expect(change.changes_count_in_associated_maintenance_window).to eq(4)
    end

    it 'returns 0 when change_window is nil' do
      allow(change).to receive(:change_window).and_return(nil)

      expect(change.changes_count_in_associated_maintenance_window).to eq(0)
    end

    it 'returns 0 when visible_changes count is 1' do
      cw = instance_double(Itil::ChangeWindow)
      visible = double('visible_changes', count: 1)
      allow(cw).to receive(:visible_changes).and_return(visible)
      allow(change).to receive(:change_window).and_return(cw)

      expect(change.changes_count_in_associated_maintenance_window).to eq(0)
    end
  end

  describe '#maintenance_window_breached' do
    let(:change) { create_change }
    let(:window_start) { Time.zone.parse('2025-03-01T08:00:00Z') }
    let(:window_end) { Time.zone.parse('2025-03-01T18:00:00Z') }
    let(:change_window) do
      instance_double(Itil::ChangeWindow, start_time: window_start, end_time: window_end)
    end

    before do
      allow(change).to receive(:change_window).and_return(change_window)
    end

    it 'returns false when change_window is nil' do
      allow(change).to receive(:change_window).and_return(nil)
      change.planned_start_date = '2025-03-01T09:00:00Z'
      change.planned_end_date = '2025-03-01T17:00:00Z'

      expect(change.maintenance_window_breached?).to be false
    end

    it 'returns false when planned_start_date is nil' do
      change.planned_start_date = nil
      change.planned_end_date = '2025-03-01T17:00:00Z'

      expect(change.maintenance_window_breached?).to be false
    end

    it 'returns false when planned_end_date is nil' do
      change.planned_start_date = '2025-03-01T09:00:00Z'
      change.planned_end_date = nil

      expect(change.maintenance_window_breached?).to be false
    end

    it 'returns false when change is within the maintenance window' do
      change.planned_start_date = '2025-03-01T09:00:00Z'
      change.planned_end_date = '2025-03-01T17:00:00Z'

      expect(change.maintenance_window_breached?).to be false
    end

    it 'returns true when planned_start_date is before window start' do
      change.planned_start_date = '2025-03-01T07:00:00Z'
      change.planned_end_date = '2025-03-01T17:00:00Z'

      expect(change.maintenance_window_breached?).to be true
    end

    it 'returns true when planned_end_date is after window end' do
      change.planned_start_date = '2025-03-01T09:00:00Z'
      change.planned_end_date = '2025-03-01T19:00:00Z'

      expect(change.maintenance_window_breached?).to be true
    end

    it 'returns true when both dates breach the window' do
      change.planned_start_date = '2025-03-01T07:00:00Z'
      change.planned_end_date = '2025-03-01T19:00:00Z'

      expect(change.maintenance_window_breached?).to be true
    end

    it 'returns false when dates exactly match window boundaries' do
      change.planned_start_date = '2025-03-01T08:00:00Z'
      change.planned_end_date = '2025-03-01T18:00:00Z'

      expect(change.maintenance_window_breached?).to be false
    end
  end

  describe '#enqueue_risk_assessment' do
    let(:change) { create_change }

    before do
      allow(Account.current).to receive(:itsm_change_risk_mgmt?).and_return(true)
      allow(change).to receive(:previous_changes).and_return({ 'priority' => [1, 4], 'updated_at' => [Time.zone.now - 1.hour, Time.zone.now] })
    end

    it 'skips enqueue when risk_calculated_by_policy_computation is true' do
      change.risk_calculated_by_policy_computation = true

      expect(SidekiqWorker).not_to receive(:enqueue)
      change.send(:enqueue_risk_assessment)
    end

    it 'enqueues RiskAssessmentWorker when risk_calculated_by_policy_computation is false' do
      change.risk_calculated_by_policy_computation = false

      expect(SidekiqWorker).to receive(:enqueue).with(
        Change::RiskAssessmentWorker,
        hash_including(change_id: change.id, account_id: change.account_id)
      )
      change.send(:enqueue_risk_assessment)
    end

    it 'enqueues RiskAssessmentWorker when risk_calculated_by_policy_computation is nil' do
      change.risk_calculated_by_policy_computation = nil

      expect(SidekiqWorker).to receive(:enqueue).with(
        Change::RiskAssessmentWorker,
        hash_including(change_id: change.id, account_id: change.account_id)
      )
      change.send(:enqueue_risk_assessment)
    end

    it 'passes enqueued_at as updated_at float' do
      change.risk_calculated_by_policy_computation = false
      freeze_time = Time.zone.now
      allow(change).to receive(:updated_at).and_return(freeze_time)

      expect(SidekiqWorker).to receive(:enqueue).with(
        Change::RiskAssessmentWorker,
        hash_including(enqueued_at: freeze_time.to_f)
      )
      change.send(:enqueue_risk_assessment)
    end

    it 'skips enqueue when change is closed' do
      change.status = Itil::ChangeConstants::CLOSED

      expect(SidekiqWorker).not_to receive(:enqueue)
      change.send(:enqueue_risk_assessment)
    end

    it 'skips enqueue when change is deleted' do
      change.deleted = true

      expect(SidekiqWorker).not_to receive(:enqueue)
      change.send(:enqueue_risk_assessment)
    end

    it 'skips enqueue when previous_changes only has updated_at' do
      allow(change).to receive(:previous_changes).and_return({ 'updated_at' => [Time.zone.now - 1.hour, Time.zone.now] })

      expect(SidekiqWorker).not_to receive(:enqueue)
      change.send(:enqueue_risk_assessment)
    end

    it 'skips enqueue when previous_changes is empty' do
      allow(change).to receive(:previous_changes).and_return({})

      expect(SidekiqWorker).not_to receive(:enqueue)
      change.send(:enqueue_risk_assessment)
    end

    it 'enqueues when previous_changes has fields besides updated_at' do
      allow(change).to receive(:previous_changes).and_return({ 'updated_at' => [Time.zone.now - 1.hour, Time.zone.now], 'priority' => [1, 4] })

      expect(SidekiqWorker).to receive(:enqueue).with(
        Change::RiskAssessmentWorker,
        hash_including(change_id: change.id)
      )
      change.send(:enqueue_risk_assessment)
    end
  end

  describe 'enqueue_risk_assessment after_commit callback' do
    context 'when itsm_change_risk_mgmt is enabled' do
       before do
         allow(Account.current).to receive(:itsm_change_risk_mgmt?).and_return(true)
       end

       it 'enqueues risk assessment on change creation' do
         Sidekiq::Testing.fake! do
           Change::RiskAssessmentWorker.clear
           create_change(requester_id: @requester.id)
           expect(Change::RiskAssessmentWorker.jobs.size).to eq(1)
         end
       end

       it 'enqueues risk assessment on change update' do
         change = create_change(requester_id: @requester.id)
         Sidekiq::Testing.fake! do
           Change::RiskAssessmentWorker.clear
           change.update(priority: 4)
           expect(Change::RiskAssessmentWorker.jobs.size).to eq(1)
         end
       end

       it 'does not enqueue risk assessment when change is closed' do
         change = create_change(requester_id: @requester.id, status: Itil::ChangeConstants::CLOSED)
         Sidekiq::Testing.fake! do
           Change::RiskAssessmentWorker.clear
           change.update(subject: 'updated subject')
           expect(Change::RiskAssessmentWorker.jobs.size).to eq(0)
         end
       end

       it 'does not enqueue risk assessment when change is soft-deleted' do
         change = create_change(requester_id: @requester.id)
         Sidekiq::Testing.fake! do
           Change::RiskAssessmentWorker.clear
           change.update(deleted: true)
           expect(Change::RiskAssessmentWorker.jobs.size).to eq(0)
         end
       end

       it 'does not enqueue when only updated_at changes' do
         change = create_change(requester_id: @requester.id)
         Sidekiq::Testing.fake! do
           Change::RiskAssessmentWorker.clear
           change.update_columns(updated_at: Time.zone.now)
           expect(Change::RiskAssessmentWorker.jobs.size).to eq(0)
         end
       end
     end

    context 'when itsm_change_risk_mgmt is disabled' do
      before do
         allow(Account.current).to receive(:itsm_change_risk_mgmt?).and_return(false)
       end

      it 'does not enqueue risk assessment on change creation' do
        Sidekiq::Testing.fake! do
           Change::RiskAssessmentWorker.clear
           create_change(requester_id: @requester.id)
           expect(Change::RiskAssessmentWorker.jobs.size).to eq(0)
         end
      end

      it 'does not enqueue risk assessment on change update' do
        change = create_change(requester_id: @requester.id)
        Sidekiq::Testing.fake! do
          Change::RiskAssessmentWorker.clear
          change.update(priority: 4)
          expect(Change::RiskAssessmentWorker.jobs.size).to eq(0)
        end
      end
    end
  end

  describe '#associated_project_items_count' do
    let(:change) { create_change }

    let(:installed_app) do
      double('InstalledApp', integrated_resources: integrated_resources_relation)
    end

    let(:integrated_resources_relation) do
      double('IntegratedResourcesRelation')
    end

    let(:scoped_relation) do
      double('ScopedRelation')
    end

    before do
      allow(Account.current).to receive(:installed_app_data).with('freshrelease').and_return(installed_app)
      allow(integrated_resources_relation).to receive(:where)
        .with(local_integratable_id: change.display_id, local_integratable_type: change.class.name)
        .and_return(scoped_relation)
    end

    it 'returns count of issues (remote_integratable_id contains hyphen)' do
      allow(scoped_relation).to receive(:where)
        .with('remote_integratable_id LIKE ?', '%-%')
        .and_return(double(size: 3))

      expect(change.associated_project_items_count(:issue)).to eq(3)
    end

    it 'returns count of projects (remote_integratable_id without hyphen)' do
      allow(scoped_relation).to receive(:where)
        .with('remote_integratable_id NOT LIKE ?', '%-%')
        .and_return(double(size: 2))

      expect(change.associated_project_items_count(:project)).to eq(2)
    end

    it 'returns 0 for unknown fr_type' do
      expect(change.associated_project_items_count(:unknown)).to eq(0)
    end

    it 'returns 0 when no matching issues exist' do
      allow(scoped_relation).to receive(:where)
        .with('remote_integratable_id LIKE ?', '%-%')
        .and_return(double(size: 0))

      expect(change.associated_project_items_count(:issue)).to eq(0)
    end
  end

  describe '#devops_work_items_count' do
    let(:change) { create_change }

    it 'returns meta count from DevopsService for work_item' do
      svc = instance_double(DevopsPlatform::DevopsService)
      allow(DevopsPlatform::DevopsService).to receive(:new)
        .with(:index, change.id, { entity_type: :work_item })
        .and_return(svc)
      allow(svc).to receive(:call).and_return('meta' => { 'count' => 4 })

      expect(change.devops_work_items_count).to eq(4)
    end
  end

  describe '#devops_pull_requests_count' do
    let(:change) { create_change }

    it 'returns meta count for pull_request' do
      svc = instance_double(DevopsPlatform::DevopsService)
      allow(DevopsPlatform::DevopsService).to receive(:new)
        .with(:index, change.id, { entity_type: :pull_request })
        .and_return(svc)
      allow(svc).to receive(:call).and_return('meta' => { 'count' => 2 })

      expect(change.devops_pull_requests_count).to eq(2)
    end
  end

  describe '#devops_pipeline_runs_count' do
    let(:change) { create_change }

    it 'returns meta count for pipeline_run' do
      svc = instance_double(DevopsPlatform::DevopsService)
      allow(DevopsPlatform::DevopsService).to receive(:new)
        .with(:index, change.id, { entity_type: :pipeline_run })
        .and_return(svc)
      allow(svc).to receive(:call).and_return('meta' => { 'count' => 9 })

      expect(change.devops_pipeline_runs_count).to eq(9)
    end
  end

  describe '#devops_entities_count' do
    let(:change) { create_change }

    it 'returns 0 and notifies on service failure' do
      svc = instance_double(DevopsPlatform::DevopsService)
      allow(DevopsPlatform::DevopsService).to receive(:new).and_return(svc)
      allow(svc).to receive(:call).and_raise(StandardError.new('devops unavailable'))

      expect(Rails.logger).to receive(:info).with(
        match(/Error in getting devops entities count for Change ID: #{change.id}/)
      )
      expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(StandardError))

      expect(change.devops_entities_count(:work_item)).to eq(0)
    end
  end
end
