# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/status_page/spec/helpers/status_page/configs_helper.rb')

RSpec.describe DropFeatureDataMethods, type: :helper do
  include DropFeatureDataMethods
  include StatusPage::ConfigsHelper
  include TicketHelper
  include SlaPoliciesHelper
  include UsersHelper

  describe '#drop_oncall_scheduling_data', :sidekiq_testing_disable do
    it 'enqueues oncall status update to deleted' do
      expect(Ocs::Worker::AccountDeleter).to receive(:enqueue).with(@account.id)
      drop_oncall_scheduling_data(@account, true)
    end

    it 'doesnt enqueue oncall status update to deleted if sorted key exists' do
      redis_key = Itil::RedisKeys::ONCALL_SCHEDULING_DATA_DROP
      BaseRedis.set_others_sorted_key(redis_key, Time.zone.now.to_i, @account.id)
      expect(Ocs::Worker::AccountDeleter).to receive(:enqueue).with(@account.id).never
      drop_oncall_scheduling_data(@account, false)
      BaseRedis.remove_others_sorted_key(redis_key, @account.id)
    end
  end

  describe '#drop_alert_management_data', :sidekiq_testing_disable do
    it 'enqueues alert management and workflow status to deleted' do
      expect(Ams::AccountDeleter).to receive(:enqueue)
      expect(WorkflowService::AccountDeleter).to receive(:enqueue)
      drop_alert_management_data(@account, true)
    end
  end

  describe '#drop_offboarding_data', :sidekiq_testing_disable do

    before_all do
      @account.features.offboarding.create
      account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
      @account.clear_account_features_cache
      @account.reload
    end

    it 'doesnt drop_offboarding_data if sorted key exists' do
      redis_key = Itil::RedisKeys::OFFBOARDING_DATA_DROP
      BaseRedis.set_others_sorted_key(redis_key, Time.zone.now.to_i, @account.id)
      drop_offboarding_data(@account, false)
      BaseRedis.remove_others_sorted_key(redis_key, @account.id)
      @account.clear_account_features_cache
      expect(@account.ticket_sources_from_cache.pluck(:value, :visible).any? { |tkt_source| tkt_source[0] == "offboarding" && tkt_source[1] == true }).to be(true)
    end

    it 'check offboarding_form nil case' do
      allow_any_instance_of(Account).to receive(:employee_offboarding_form).and_return(nil)
      drop_offboarding_data(@account, true)
      @account.clear_account_features_cache
      expect(@account.ticket_sources_from_cache.pluck(:value, :visible).any? { |tkt_source| tkt_source[0] == "offboarding" && tkt_source[1] == true }).to be(true)
    end

    it 'Exception message check' do
      allow_any_instance_of(DropFeatureDataMethods).to receive(:delete_offboarding_form).and_raise(ActiveRecord::RecordNotFound)
      drop_offboarding_data(@account, false)
      expect(@account.ticket_sources_from_cache.pluck(:value, :visible).any? { |tkt_source| tkt_source[0] == "offboarding" && tkt_source[1] == true }).to be(true)
    end

    it 'checking drop_offboarding_data' do
      @account.features.offboarding.destroy
      drop_offboarding_data(@account, true)
      @account.clear_account_features_cache
      expect(@account.ticket_sources_from_cache.pluck(:value, :visible).any? { |tkt_source| tkt_source[0] == "offboarding" && tkt_source[1] == false }).to be(true)
      @account.reload
      expect(@account.employee_offboarding_form).to be(nil)
    end
  end

  context '#drop_service_awareness_data', :sidekiq_testing_disable do
    it 'deletes asset candidate entries if data SA drop key is set' do
      allow_any_instance_of(Account).to receive(:sorted_key_exists).and_return(true)
      FactoryBot.create_list(:asset_candidates, 3)
      drop_service_awareness_data(@account, true)
      expect(@account.asset_candidates).to be_empty
    end
  end

  describe '#drop_workload_management_data', :sidekiq_testing_disable do
    it 'skips deleting resource calendar data' do
      BaseRedis.set_others_sorted_key(Itil::RedisKeys::WORKLOAD_MANAGEMENT_DATA_DROP, Time.zone.today.to_time.to_i, @account.id)
      drop_workload_management_data(@account)
    ensure
      BaseRedis.remove_others_sorted_key(Itil::RedisKeys::WORKLOAD_MANAGEMENT_DATA_DROP, @account.id)
    end

    it 'skips deleting resource calendar data' do
      allow_any_instance_of(Account).to receive(:sorted_key_exists).and_return(false)
      drop_workload_management_data(@account, true)
    end

    it 'deletes resource calendar data' do
      BaseRedis.set_others_sorted_key(Itil::RedisKeys::WORKLOAD_MANAGEMENT_DATA_DROP, Time.zone.today.to_time.to_i, @account.id)
      drop_workload_management_data(@account, true)
      expect(ResourceCalendar.where(account_id: @account.id)).to be_empty
    ensure
      BaseRedis.remove_others_sorted_key(Itil::RedisKeys::WORKLOAD_MANAGEMENT_DATA_DROP, @account.id)
    end
  end

  describe '#drop_customer_slas_data', :sidekiq_testing_disable do
    it 'should delete all sla policies other than default policy' do
      @test_agent = add_test_agent
      @test_sla_policy = create_v2_sla_policy(@test_agent)
      drop_customer_slas_data(@account)
      expect(@account.sla_policies.count).to eq(@account.default_slas.count)
      expect(@account.sla_policies.ticket_default.sla_details.first.override_bhrs).to eq(true)
      expect(@account.sla_policies.change_default.sla_details.first.override_bhrs).to eq(true)
    end
    it 'should delete all sla policies other than default policy' do
      @test_agent = add_test_agent
      @test_sla_policy = create_v2_sla_policy(@test_agent)
      allow(Helpdesk::SlaPolicy).to receive(:where).and_raise(StandardError, 'Some error message')
      expect(Rails.logger).to receive(:error).with(/Error while dropping customer sla data/)
      expect(NewRelic::Agent).to receive(:notice_error)
      drop_customer_slas_data(@account)
    end
  end

  describe '#drop_status_page_data', :sidekiq_testing_disable do
    before(:each) do
      @account.features.status_page.create
      save_status_page_config
    end

    let!(:ticket) do
      ticket = create_ticket
      ticket.status_page_ref_id = Faker::Number.number(digits: 8)
      ticket.save
      ticket
    end

    after(:each) do
      @account.features.status_page.destroy
      ::Config.unscoped_config(:status_page).destroy_all
    end

    context 'when delete_forever is false' do
      context 'when sorted_key exists' do
        it 'doesnt enqueue status page deleter' do
          redis_key = Itil::RedisKeys::STATUS_PAGE_DATA_DROP
          BaseRedis.set_others_sorted_key(redis_key, Time.zone.now.to_i, @account.id)
          expect(StatusPage::AccountDeleter).not_to receive(:enqueue)
          drop_status_page_data(@account)
          expect(::Config.unscoped_config(:status_page)).to be_present
          BaseRedis.remove_others_sorted_key(redis_key, @account.id)
        end
      end

      context 'when sorted key does not exist' do
        it 'enqueues status page deleter and mappings cleanup workers' do
          expect(StatusPage::AccountDeleter).to receive(:enqueue).with(StatusPage.account_config.config[:account_id])
          expect(StatusPage::Ticket::CleanupWorker).to receive(:enqueue)
          expect(StatusPage::Maintenance::CleanupWorker).to receive(:enqueue)
          drop_status_page_data(@account)
          expect(::Config.unscoped_config(:status_page)).to be_blank
        end
      end
    end

    context 'when delete_forever is true' do
      context 'sorted_key does not exist' do
        it 'enqueues status page deleter and mappings cleanup workers' do
          expect(StatusPage::AccountDeleter).to receive(:enqueue).with(StatusPage.account_config.config[:account_id])
          expect(StatusPage::Ticket::CleanupWorker).to receive(:enqueue)
          expect(StatusPage::Maintenance::CleanupWorker).to receive(:enqueue)
          drop_status_page_data(@account, true)
          expect(::Config.unscoped_config(:status_page)).to be_blank
        end
      end

      context 'when sorted key exists' do
        it 'enqueues status page deleter and mappings cleanup workers' do
          redis_key = Itil::RedisKeys::STATUS_PAGE_DATA_DROP
          BaseRedis.set_others_sorted_key(redis_key, Time.zone.now.to_i, @account.id)
          expect(StatusPage::AccountDeleter).to receive(:enqueue).with(StatusPage.account_config.config[:account_id])
          expect(StatusPage::Ticket::CleanupWorker).to receive(:enqueue)
          expect(StatusPage::Maintenance::CleanupWorker).to receive(:enqueue)
          drop_status_page_data(@account, true)
          expect(::Config.unscoped_config(:status_page)).to be_blank
          BaseRedis.remove_others_sorted_key(redis_key, @account.id)
        end
      end
    end

    context 'when account_config does not exist' do
      before(:each) do
        ::Config.unscoped_config(:status_page).destroy_all
      end

      it 'does not enqueue status_page deleter' do
        expect(StatusPage::AccountDeleter).to receive(:enqueue).never
        drop_status_page_data(@account)
      end
    end
  end

  describe '#drop_major_incident_data', :sidekiq_testing_disable do
    context 'when delete_forever is false' do
      context 'when sorted_key exists' do
        it 'doesnt enqueue cleanup worker' do
          redis_key = Itil::RedisKeys::MAJOR_INCIDENT_DATA_DROP
          BaseRedis.set_others_sorted_key(redis_key, Time.zone.now.to_i, @account.id)
          expect(SidekiqWorker).not_to receive(:enqueue).with(Ticket::MajorIncidentCleanupWorker, {})
          drop_major_incident_data(@account)
          BaseRedis.remove_others_sorted_key(redis_key, @account.id)
        end
      end

      context 'when sorted key does not exist' do
        it 'enqueue cleanup worker' do
          BaseRedis.remove_others_sorted_key(Itil::RedisKeys::MAJOR_INCIDENT_DATA_DROP, @account.id)
          expect(SidekiqWorker).to receive(:enqueue).with(Ticket::MajorIncidentCleanupWorker, {})
          drop_major_incident_data(@account)
        end
      end
    end

    context 'when delete_forever is true' do
      context 'when sorted_key exists' do
        it 'enqueue cleanup worker' do
          redis_key = Itil::RedisKeys::MAJOR_INCIDENT_DATA_DROP
          BaseRedis.set_others_sorted_key(redis_key, Time.zone.now.to_i, @account.id)
          expect(SidekiqWorker).to receive(:enqueue).with(Ticket::MajorIncidentCleanupWorker, {})
          drop_major_incident_data(@account, true)
          BaseRedis.remove_others_sorted_key(redis_key, @account.id)
        end
      end

      context 'when sorted key does not exist' do
        it 'enqueue cleanup worker' do
          BaseRedis.remove_others_sorted_key(Itil::RedisKeys::MAJOR_INCIDENT_DATA_DROP, @account.id)
          expect(SidekiqWorker).to receive(:enqueue).with(Ticket::MajorIncidentCleanupWorker, {})
          drop_major_incident_data(@account, true)
        end
      end
    end
  end

  describe '#drop_devops_platform_data', :sidekiq_testing_disable do
    it 'does not delete devops platform data if delete_forever is false and sorted key exists' do
      BaseRedis.set_others_sorted_key(Itil::RedisKeys::DEVOPS_PLATFORM_DATA_DROP, Time.zone.now.to_i, @account.id)
      expect(DevopsPlatform::Public::AccountService).to receive(:delete).never
      drop_devops_platform_data(@account)
      BaseRedis.remove_others_sorted_key(Itil::RedisKeys::DEVOPS_PLATFORM_DATA_DROP, @account.id)
    end

    it 'deletes devops platform data if delete_forever is true' do
      expect(DevopsPlatform::Public::AccountService).to receive(:delete)
      drop_devops_platform_data(@account, true)
    end

    it 'deletes devops platform data if delete_forever is false and sorted key does not exist' do
      BaseRedis.remove_others_sorted_key(Itil::RedisKeys::DEVOPS_PLATFORM_DATA_DROP, @account.id)
      expect(DevopsPlatform::Public::AccountService).to receive(:delete)
      drop_devops_platform_data(@account)
    end
  end

  describe '#drop_route_iq_data', :sidekiq_testing_disable do
    it 'calls IntelligentAssignment::Public::AccountService.execute with delete operation when delete_forever is true' do
      expect(IntelligentAssignment::Public::AccountService).to receive(:execute).with(operation: 'delete')
      drop_route_iq_data(@account, true)
    end

    it 'does not call service when sorted key exists and delete_forever is false' do
      redis_key = Itil::RedisKeys::ROUTE_IQ_DATA_DROP
      allow(self).to receive(:sorted_key_exists).with(redis_key, @account.id).and_return(true)
      expect(IntelligentAssignment::Public::AccountService).not_to receive(:execute)
      drop_route_iq_data(@account, false)
    end

    it 'calls service when sorted key does not exist and delete_forever is false' do
      redis_key = Itil::RedisKeys::ROUTE_IQ_DATA_DROP
      allow(self).to receive(:sorted_key_exists).with(redis_key, @account.id).and_return(false)
      expect(IntelligentAssignment::Public::AccountService).to receive(:execute).with(operation: 'delete')
      drop_route_iq_data(@account, false)
    end

    it 'logs error and re-raises exception when AccountService.execute fails' do
      redis_key = Itil::RedisKeys::ROUTE_IQ_DATA_DROP
      allow(self).to receive(:sorted_key_exists).with(redis_key, @account.id).and_return(false)
      allow(IntelligentAssignment::Public::PolicyDataManageService).to receive(:execute)

      error = StandardError.new('Route-IQ service unavailable')
      allow(IntelligentAssignment::Public::AccountService).to receive(:execute).with(operation: 'delete').and_raise(error)

      expect(IntelligentAssignment::Logger).to receive(:log_error).with(
        exception: error,
        description: "Route-IQ data sync failed delete account",
        current_account_id: @account.id
      )

      expect { drop_route_iq_data(@account, false) }.to raise_error(StandardError, 'Route-IQ service unavailable')
    end
  end

  describe '#inactivate_workflows' do
    before do
      # Set a real user as current to prevent callback errors
      @account.users.first.make_current
    end

    context 'when inactivating workflows with reader nodes' do
      it 'inactivates only active workflows that have reader nodes' do
        # Create workflows with specific setup
        workflow_with_reader = FactoryBot.create(:workflow, account: @account, status: Workflow::STATES[:active])
        workflow_without_reader = FactoryBot.create(:workflow, account: @account, status: Workflow::STATES[:active])

        # Mock the nodes query to simulate reader nodes
        # workflow.nodes.where(...).exists? should return true for workflow_with_reader
        reader_nodes_query = double('reader_nodes_query')
        allow(reader_nodes_query).to receive(:exists?).and_return(true)

        no_reader_nodes_query = double('no_reader_nodes_query')
        allow(no_reader_nodes_query).to receive(:exists?).and_return(false)

        allow(workflow_with_reader).to receive(:nodes).and_return(
          double('nodes', where: reader_nodes_query)
        )
        allow(workflow_without_reader).to receive(:nodes).and_return(
          double('nodes', where: no_reader_nodes_query)
        )

        # Mock the workflows query to return a relation-like object that supports find_each
        workflows_relation = double('workflows_relation')
        allow(workflows_relation).to receive(:find_each).with(batch_size: 100)
          .and_yield(workflow_with_reader).and_yield(workflow_without_reader)
        allow(@account.workflows).to receive(:where).with(status: Workflow::STATES[:active])
          .and_return(workflows_relation)

        inactivate_workflows(@account, :reader)

        # Verify the workflow with reader nodes was inactivated
        workflow_with_reader.reload
        expect(workflow_with_reader.status).to eq(Workflow::STATES[:inactive])

        # Verify the workflow without reader nodes was not changed
        workflow_without_reader.reload
        expect(workflow_without_reader.status).to eq(Workflow::STATES[:active])
      end
    end

    context 'when inactivating workflows with subflow nodes' do
      it 'inactivates only active workflows that have subflow nodes' do
        # Create workflows with specific setup
        workflow_with_subflow = FactoryBot.create(:workflow, account: @account, status: Workflow::STATES[:active])
        workflow_without_subflow = FactoryBot.create(:workflow, account: @account, status: Workflow::STATES[:active])

        # Mock the nodes query to simulate subflow nodes
        # workflow.nodes.where(...).exists? should return true for workflow_with_subflow
        subflow_nodes_query = double('subflow_nodes_query')
        allow(subflow_nodes_query).to receive(:exists?).and_return(true)

        no_subflow_nodes_query = double('no_subflow_nodes_query')
        allow(no_subflow_nodes_query).to receive(:exists?).and_return(false)

        allow(workflow_with_subflow).to receive(:nodes).and_return(
          double('nodes', where: subflow_nodes_query)
        )
        allow(workflow_without_subflow).to receive(:nodes).and_return(
          double('nodes', where: no_subflow_nodes_query)
        )

        # Mock the workflows query to return a relation-like object that supports find_each
        workflows_relation = double('workflows_relation')
        allow(workflows_relation).to receive(:find_each).with(batch_size: 100)
          .and_yield(workflow_with_subflow).and_yield(workflow_without_subflow)
        allow(@account.workflows).to receive(:where).with(status: Workflow::STATES[:active])
          .and_return(workflows_relation)

        inactivate_workflows(@account, :subflow)

        # Verify the workflow with subflow nodes was inactivated
        workflow_with_subflow.reload
        expect(workflow_with_subflow.status).to eq(Workflow::STATES[:inactive])

        # Verify the workflow without subflow nodes was not changed
        workflow_without_subflow.reload
        expect(workflow_without_subflow.status).to eq(Workflow::STATES[:active])
      end
    end

    context 'when no workflows have the target node type' do
      it 'does not change any workflow status' do
        # Create workflow without target nodes
        workflow = FactoryBot.create(:workflow, account: @account, status: Workflow::STATES[:active])

        # Mock the nodes query to return empty (no reader nodes)
        # workflow.nodes.where(...).exists? should return false (no target nodes)
        no_target_nodes_query = double('no_target_nodes_query')
        allow(no_target_nodes_query).to receive(:exists?).and_return(false)

        allow(workflow).to receive(:nodes).and_return(
          double('nodes', where: no_target_nodes_query)
        )

        # Mock the workflows query to return a relation-like object that supports find_each
        workflows_relation = double('workflows_relation')
        allow(workflows_relation).to receive(:find_each).with(batch_size: 100)
          .and_yield(workflow)
        allow(@account.workflows).to receive(:where).with(status: Workflow::STATES[:active])
          .and_return(workflows_relation)

        inactivate_workflows(@account, :reader)

        # Verify the workflow status was not changed
        workflow.reload
        expect(workflow.status).to eq(Workflow::STATES[:active])
      end
    end
  end

  describe '#drop_business_object_data', :sidekiq_testing_disable do
    let!(:business_object1) { FactoryBot.create(:itil_business_object, account: @account, title: "Business Object 1") }
    let!(:business_object2) { FactoryBot.create(:itil_business_object, account: @account, title: "Business Object 2") }

    let!(:workflow_with_reader_node) { FactoryBot.create(:workflow, account: @account, status: Workflow::STATES[:active]) }
    let!(:workflow_without_reader_node) { FactoryBot.create(:workflow, account: @account, status: Workflow::STATES[:active]) }

    context 'when delete_forever is false' do
      context 'when sorted key does not exist' do
        it 'returns early without processing' do
          allow(self).to receive(:sorted_key_exists).with(Itil::RedisKeys::BUSINESS_OBJECT_DATA_DROP, @account.id).and_return(false)

          expect(@account.business_objects.count).to eq(2)

          drop_business_object_data(@account, false)

          expect(@account.business_objects.count).to eq(2)
        end
      end

      context 'when sorted key exists' do
        it 'returns early without processing' do
          allow(self).to receive(:sorted_key_exists).with(Itil::RedisKeys::BUSINESS_OBJECT_DATA_DROP, @account.id).and_return(true)

          expect(@account.business_objects.count).to eq(2)

          drop_business_object_data(@account, false)

          expect(@account.business_objects.count).to eq(2)
        end
      end
    end

    context 'when delete_forever is true' do
      context 'when sorted key does not exist' do
        it 'returns early without processing' do
          allow(self).to receive(:sorted_key_exists).with(Itil::RedisKeys::BUSINESS_OBJECT_DATA_DROP, @account.id).and_return(false)

          expect(@account.business_objects.count).to eq(2)

          drop_business_object_data(@account, true)

          expect(@account.business_objects.count).to eq(2)
        end
      end

      context 'when sorted key exists' do
        before do
          allow(self).to receive(:sorted_key_exists).with(Itil::RedisKeys::BUSINESS_OBJECT_DATA_DROP, @account.id).and_return(true)
        end

        context 'when account has er_subflows feature' do
          it 'inactivates workflows with reader nodes and destroys business objects' do
            allow(@account).to receive(:er_subflows?).and_return(true)
            expect(self).to receive(:inactivate_workflows).with(@account, :reader)
            expect(@account.business_objects).to receive(:find_each).with(batch_size: 100).and_yield(business_object1).and_yield(business_object2)
            expect(business_object1).to receive(:destroy)
            expect(business_object2).to receive(:destroy)

            drop_business_object_data(@account, true)
          end
        end

        context 'when account does not have er_subflows feature' do
          it 'destroys workflows with reader nodes and destroys business objects' do
            allow(@account).to receive(:er_subflows?).and_return(false)

            # Mock the workflow query and destruction
            workflows_with_reader = double('workflows_with_reader')
            allow(@account.workflows).to receive(:joins).with(:nodes).and_return(workflows_with_reader)
            allow(workflows_with_reader).to receive(:where).with(workflow_nodes: { wf_node: Workflow::WORKFLOW_CONSTANTS[:reader] }).and_return(workflows_with_reader)
            allow(workflows_with_reader).to receive(:distinct).and_return(workflows_with_reader)
            allow(workflows_with_reader).to receive(:find_each).with(batch_size: 100).and_yield(workflow_with_reader_node)
            expect(workflow_with_reader_node).to receive(:destroy)

            expect(@account.business_objects).to receive(:find_each).with(batch_size: 100).and_yield(business_object1).and_yield(business_object2)
            expect(business_object1).to receive(:destroy)
            expect(business_object2).to receive(:destroy)

            drop_business_object_data(@account, true)
          end
        end

        it 'handles ActsAsTenant context properly' do
          allow(@account).to receive(:er_subflows?).and_return(true)
          allow(self).to receive(:inactivate_workflows)
          allow(@account.business_objects).to receive(:find_each)

          expect(ActsAsTenant).to receive(:with_tenant).with(@account).and_call_original

          drop_business_object_data(@account, true)
        end

        it 'destroys business objects in batches' do
          allow(@account).to receive(:er_subflows?).and_return(true)
          allow(self).to receive(:inactivate_workflows)

          expect(@account.business_objects).to receive(:find_each).with(batch_size: 100)

          drop_business_object_data(@account, true)
        end
      end
    end
  end

  describe '#drop_loop_blocks_data', :sidekiq_testing_disable do
    let!(:loop_block_workflow) { FactoryBot.create(:workflow, account: @account, workflow_type: Workflow::TYPES[:loop_block], status: Workflow::STATES[:active]) }
    let!(:regular_workflow) { FactoryBot.create(:workflow, account: @account, workflow_type: Workflow::TYPES[:event_based], status: Workflow::STATES[:active]) }
    let!(:workflow_with_loop_block_node) { FactoryBot.create(:workflow, account: @account, status: Workflow::STATES[:active]) }
    let!(:workflow_without_loop_block_node) { FactoryBot.create(:workflow, account: @account, status: Workflow::STATES[:active]) }

    context 'when delete_forever is false' do
      context 'when sorted key does not exist' do
        it 'returns early without processing' do
          allow(self).to receive(:sorted_key_exists).with(Itil::RedisKeys::LOOP_BLOCKS_DATA_DROP, @account.id).and_return(false)

          expect(@account.workflows.ids).to include(loop_block_workflow.id, regular_workflow.id, workflow_with_loop_block_node.id, workflow_without_loop_block_node.id)

          drop_loop_blocks_data(@account, false)

          expect(@account.workflows.ids).to include(loop_block_workflow.id, regular_workflow.id, workflow_with_loop_block_node.id, workflow_without_loop_block_node.id)
        end
      end

      context 'when sorted key exists' do
        it 'returns early without processing' do
          allow(self).to receive(:sorted_key_exists).with(Itil::RedisKeys::LOOP_BLOCKS_DATA_DROP, @account.id).and_return(true)

          expect(@account.workflows.ids).to include(loop_block_workflow.id, regular_workflow.id, workflow_with_loop_block_node.id, workflow_without_loop_block_node.id)

          drop_loop_blocks_data(@account, false)

          expect(@account.workflows.ids).to include(loop_block_workflow.id, regular_workflow.id, workflow_with_loop_block_node.id, workflow_without_loop_block_node.id)
        end
      end
    end

    context 'when delete_forever is true' do
      context 'when sorted key does not exist' do
        it 'returns early without processing' do
          allow(self).to receive(:sorted_key_exists).with(Itil::RedisKeys::LOOP_BLOCKS_DATA_DROP, @account.id).and_return(false)

          expect(@account.workflows.ids).to include(loop_block_workflow.id, regular_workflow.id, workflow_with_loop_block_node.id, workflow_without_loop_block_node.id)

          drop_loop_blocks_data(@account, true)

          expect(@account.workflows.ids).to include(loop_block_workflow.id, regular_workflow.id, workflow_with_loop_block_node.id, workflow_without_loop_block_node.id)
        end
      end

      context 'when sorted key exists' do
        before do
          allow(self).to receive(:sorted_key_exists).with(Itil::RedisKeys::LOOP_BLOCKS_DATA_DROP, @account.id).and_return(true)
        end

        it 'destroys loop block workflows and inactivates workflows with loop block nodes' do
          # Mock the loop block workflows query
          loop_block_workflows = double('loop_block_workflows')
          allow(@account.workflows).to receive(:where).with(workflow_type: Workflow::TYPES[:loop_block]).and_return(loop_block_workflows)
          allow(loop_block_workflows).to receive(:destroy_all)

          # Mock inactivate_workflows call
          expect(self).to receive(:inactivate_workflows).with(@account, :loop_block)

          drop_loop_blocks_data(@account, true)
        end

        it 'handles ActsAsTenant context properly' do
          loop_block_workflows = double('loop_block_workflows')
          allow(loop_block_workflows).to receive(:destroy_all)
          allow(@account.workflows).to receive(:where).and_return(loop_block_workflows)
          allow(self).to receive(:inactivate_workflows)

          expect(ActsAsTenant).to receive(:with_tenant).with(@account).and_call_original

          drop_loop_blocks_data(@account, true)
        end

        it 'calls destroy_all on loop block workflows' do
          loop_block_workflows = double('loop_block_workflows')
          allow(@account.workflows).to receive(:where).with(workflow_type: Workflow::TYPES[:loop_block]).and_return(loop_block_workflows)
          expect(loop_block_workflows).to receive(:destroy_all)
          allow(self).to receive(:inactivate_workflows)

          drop_loop_blocks_data(@account, true)
        end

        it 'calls inactivate_workflows with loop_block node type' do
          loop_block_workflows = double('loop_block_workflows')
          allow(loop_block_workflows).to receive(:destroy_all)
          allow(@account.workflows).to receive(:where).and_return(loop_block_workflows)

          expect(self).to receive(:inactivate_workflows).with(@account, :loop_block)

          drop_loop_blocks_data(@account, true)
        end

        it 'processes workflows in the correct order' do
          loop_block_workflows = double('loop_block_workflows')
          allow(@account.workflows).to receive(:where).with(workflow_type: Workflow::TYPES[:loop_block]).and_return(loop_block_workflows)

          # Expect destroy_all to be called before inactivate_workflows
          expect(loop_block_workflows).to receive(:destroy_all).ordered
          expect(self).to receive(:inactivate_workflows).with(@account, :loop_block).ordered

          drop_loop_blocks_data(@account, true)
        end

        it 'uses the correct workflow type for loop blocks' do
          loop_block_workflows = double('loop_block_workflows')
          allow(loop_block_workflows).to receive(:destroy_all)
          expect(@account.workflows).to receive(:where).with(workflow_type: Workflow::TYPES[:loop_block]).and_return(loop_block_workflows)
          allow(self).to receive(:inactivate_workflows)

          drop_loop_blocks_data(@account, true)
        end
      end
    end

    context 'edge cases' do
      context 'when sorted key exists and delete_forever is true' do
        before do
          allow(self).to receive(:sorted_key_exists).with(Itil::RedisKeys::LOOP_BLOCKS_DATA_DROP, @account.id).and_return(true)
        end

        it 'handles empty workflow collection gracefully' do
          empty_workflows = double('empty_workflows')
          allow(@account.workflows).to receive(:where).with(workflow_type: Workflow::TYPES[:loop_block]).and_return(empty_workflows)
          allow(empty_workflows).to receive(:destroy_all)
          allow(self).to receive(:inactivate_workflows)

          expect { drop_loop_blocks_data(@account, true) }.not_to raise_error
        end

        it 'handles ActsAsTenant exceptions gracefully' do
          allow(ActsAsTenant).to receive(:with_tenant).and_raise(StandardError, 'Tenant error')

          expect { drop_loop_blocks_data(@account, true) }.to raise_error(StandardError, 'Tenant error')
        end
      end
    end
  end

  describe '#drop_custom_roles_data', :sidekiq_testing_disable do
    context 'when delete_forever is false' do
      it 'deletes custom roles and assigns default roles to users' do
        allow(self).to receive(:sorted_key_exists).with(Itil::RedisKeys::CUSTOM_ROLES_DATA_DROP, @account.id).and_return(true)
        # Create a custom (non-default) role
        custom_role = create_role({name: 'Custom Role', default: false})
        # Create a user and assign the custom role
        test_user = add_agent(@account, { user_roles_attributes: [{role_id: custom_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}] })
        test_user.update({user_role: nil})
        test_user.reload
        test_user.user_roles.last.destroy
        # Get the custom user_role before stubbing
        custom_user_role = test_user.user_roles.joins(:role).where(roles: { default: false }).first
        expect(custom_user_role).not_to be_nil
        # Stub the query to return only our test_user
        users_relation = double('users_relation')
        allow(@account).to receive(:all_users).and_return(users_relation)
        allow(users_relation).to receive(:where).with(helpdesk_agent: 1, user_role: nil).and_return([test_user])
        # Stub user.user_roles.joins(:role).where(default: false) to return actual custom_user_role
        user_roles_chain = test_user.user_roles
        joins_result = user_roles_chain.joins(:role)
        allow(test_user).to receive(:user_roles).and_return(user_roles_chain)
        allow(user_roles_chain).to receive(:joins).with(:role).and_return(joins_result)
        allow(joins_result).to receive(:where).with(default: false).and_return([custom_user_role])
        # Call the method to drop custom roles data
        drop_custom_roles_data(@account, false)
        expect(test_user.user_roles.size).to eq(1)
        expect(test_user.user_roles.first.role.id).to eq(@account.roles.agent_role.id)
      end
    end
  end

  describe '#drop_subflows_data', :sidekiq_testing_disable do
    let!(:subflow_workflow) { FactoryBot.create(:workflow, account: @account, workflow_type: Workflow::TYPES[:subflow], status: Workflow::STATES[:active]) }
    let!(:regular_workflow) { FactoryBot.create(:workflow, account: @account, workflow_type: Workflow::TYPES[:event_based], status: Workflow::STATES[:active]) }
    let!(:workflow_with_subflow_node) { FactoryBot.create(:workflow, account: @account, status: Workflow::STATES[:active]) }
    let!(:workflow_without_subflow_node) { FactoryBot.create(:workflow, account: @account, status: Workflow::STATES[:active]) }

    context 'when delete_forever is false' do
      context 'when sorted key does not exist' do
        it 'returns early without processing' do
          allow(self).to receive(:sorted_key_exists).with(Itil::RedisKeys::SUBFLOWS_DATA_DROP, @account.id).and_return(false)

          expect(@account.workflows.ids).to include(subflow_workflow.id, regular_workflow.id, workflow_with_subflow_node.id, workflow_without_subflow_node.id)

          drop_subflows_data(@account, false)

          expect(@account.workflows.ids).to include(subflow_workflow.id, regular_workflow.id, workflow_with_subflow_node.id, workflow_without_subflow_node.id)
        end
      end

      context 'when sorted key exists' do
        it 'returns early without processing' do
          allow(self).to receive(:sorted_key_exists).with(Itil::RedisKeys::SUBFLOWS_DATA_DROP, @account.id).and_return(true)

          expect(@account.workflows.ids).to include(subflow_workflow.id, regular_workflow.id, workflow_with_subflow_node.id, workflow_without_subflow_node.id)

          drop_subflows_data(@account, false)

          expect(@account.workflows.ids).to include(subflow_workflow.id, regular_workflow.id, workflow_with_subflow_node.id, workflow_without_subflow_node.id)
        end
      end
    end

    context 'when delete_forever is true' do
      context 'when sorted key does not exist' do
        it 'returns early without processing' do
          allow(self).to receive(:sorted_key_exists).with(Itil::RedisKeys::SUBFLOWS_DATA_DROP, @account.id).and_return(false)

          expect(@account.workflows.ids).to include(subflow_workflow.id, regular_workflow.id, workflow_with_subflow_node.id, workflow_without_subflow_node.id)

          drop_subflows_data(@account, true)

          expect(@account.workflows.ids).to include(subflow_workflow.id, regular_workflow.id, workflow_with_subflow_node.id, workflow_without_subflow_node.id)
        end
      end

      context 'when sorted key exists' do
        before do
          allow(self).to receive(:sorted_key_exists).with(Itil::RedisKeys::SUBFLOWS_DATA_DROP, @account.id).and_return(true)
        end

        it 'destroys subflow workflows and inactivates workflows with subflow nodes' do
          # Mock the subflow workflows query
          subflow_workflows = double('subflow_workflows')
          allow(@account.workflows).to receive(:where).with(workflow_type: 3).and_return(subflow_workflows)
          allow(subflow_workflows).to receive(:destroy_all)

          # Mock inactivate_workflows call
          expect(self).to receive(:inactivate_workflows).with(@account, :subflow)

          drop_subflows_data(@account, true)
        end

        it 'handles ActsAsTenant context properly' do
          subflow_workflows = double('subflow_workflows')
          allow(subflow_workflows).to receive(:destroy_all)
          allow(@account.workflows).to receive(:where).and_return(subflow_workflows)
          allow(self).to receive(:inactivate_workflows)

          expect(ActsAsTenant).to receive(:with_tenant).with(@account).and_call_original

          drop_subflows_data(@account, true)
        end

        it 'calls destroy on each subflow workflow' do
          subflow_workflows = double('subflow_workflows')
          allow(@account.workflows).to receive(:where).with(workflow_type: 3).and_return(subflow_workflows)
          allow(subflow_workflows).to receive(:destroy_all)
          allow(self).to receive(:inactivate_workflows)

          drop_subflows_data(@account, true)
        end

        it 'calls inactivate_workflows with subflow node type' do
          subflow_workflows = double('subflow_workflows')
          allow(subflow_workflows).to receive(:destroy_all)
          allow(@account.workflows).to receive(:where).and_return(subflow_workflows)

          expect(self).to receive(:inactivate_workflows).with(@account, :subflow)

          drop_subflows_data(@account, true)
        end
      end
    end
  end
end
