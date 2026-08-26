# frozen_string_literal: true

require 'spec_helper'

describe Workflow::Service::ContextCleanupHelper, type: :helper do
  include TicketHelper
  include WorkflowsHelper
  include WorkspaceHelper

  let(:workflow_id) { Random.rand(1000) }
  let(:execution_job_id) { SecureRandom.hex(8) }
  let(:subflow_node_id) { Random.rand(10000) }

  before_all do
    @account.make_current
    @evaluate_on = create_ticket
    @workflow = create_workflow({
      account_id: @account.id,
      module_id: Workflow::WF_MODULES_LIST['ticket'],
      workspace_id: Workspace.primary_workspace_display_id,
      workflow_type: Workflow::Constants::EVENT_BASED_WF_TYPE
    })
  end

  before do
    @cleanup_helper = Workflow::Service::ContextCleanupHelper.new(@evaluate_on)
    allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:load_job_id).and_return(execution_job_id)
    allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:clear_job_id)
    allow(CloudAdapter::Storage).to receive(:delete)
    allow(Rails.logger).to receive(:info)
  end

  describe '#initialize' do
    # Happy Scenario: Initialization with evaluate_on object
    it 'should initialize with evaluate_on object' do
      helper = Workflow::Service::ContextCleanupHelper.new(@evaluate_on)
      expect(helper.instance_variable_get(:@evaluate_on)).to eq(@evaluate_on)
    end
  end

  describe '#clear_context_data_for_workflow' do
    let(:expected_file_name) { Workflow::FunctionalDataUtil::CONTEXT_DATA_FILE_NAME % { job_id: execution_job_id } }

    # Happy Scenario: Successfully clears workflow context data
    it 'should clear context data for workflow successfully' do
      expect(CloudAdapter::Storage).to receive(:delete).with(expected_file_name, S3_CONFIG[:bucket])
      expect(Rails.logger).to receive(:info).with("Clearing context data for workflow #{@workflow.id} on #{@evaluate_on.id}")

      @cleanup_helper.clear_context_data_for_workflow(@workflow)
    end

    # Happy Scenario: Creates ExecutionJobTracker with correct parameters
    it 'should create ExecutionJobTracker with correct parameters' do
      expect(Workflow::ExecutionJobTracker).to receive(:new).with(
        @evaluate_on,
        @workflow.id,
        { tracker_method: :clear_context_data }
      ).and_call_original

      @cleanup_helper.clear_context_data_for_workflow(@workflow)
    end

    # Happy Scenario: Calls clear_job_id after deletion
    it 'should clear job_id after successful deletion' do
      tracker = instance_double(Workflow::ExecutionJobTracker)
      allow(Workflow::ExecutionJobTracker).to receive(:new).and_return(tracker)
      allow(tracker).to receive(:load_job_id).and_return(execution_job_id)
      expect(tracker).to receive(:clear_job_id)

      @cleanup_helper.clear_context_data_for_workflow(@workflow)
    end

    # Edge Case: Handles EOFError during deletion
    it 'should handle EOFError during deletion and still clear job_id' do
      eof_error = EOFError.new("Connection closed")
      allow(CloudAdapter::Storage).to receive(:delete).and_raise(eof_error)

      tracker = instance_double(Workflow::ExecutionJobTracker)
      allow(Workflow::ExecutionJobTracker).to receive(:new).and_return(tracker)
      allow(tracker).to receive(:load_job_id).and_return(execution_job_id)
      expect(tracker).to receive(:clear_job_id)

      expect(Rails.logger).to receive(:info).with(
        "Account: #{Account.current.id} EOFError on delete_object for #{expected_file_name}, error: #{eof_error.inspect}"
      )

      expect { @cleanup_helper.clear_context_data_for_workflow(@workflow) }.not_to raise_error
    end

    # Edge Case: Ensures clear_job_id is called even when exception occurs
    it 'should ensure clear_job_id is called even when CloudAdapter::Storage.delete raises exception' do
      allow(CloudAdapter::Storage).to receive(:delete).and_raise(StandardError.new("Unexpected error"))

      tracker = instance_double(Workflow::ExecutionJobTracker)
      allow(Workflow::ExecutionJobTracker).to receive(:new).and_return(tracker)
      allow(tracker).to receive(:load_job_id).and_return(execution_job_id)
      expect(tracker).to receive(:clear_job_id)

      expect { @cleanup_helper.clear_context_data_for_workflow(@workflow) }.to raise_error(StandardError)
    end
  end

  describe '#clear_context_data_for_subflow' do
    let(:expected_file_name) do
      Workflow::FunctionalDataUtil::CONTEXT_DATA_SUBFLOW_FILE_NAME % {
        evaluate_on_id: @evaluate_on.id,
        job_id: execution_job_id,
        subflow_node_id: subflow_node_id,
        iteration: 0
      }
    end

    before do
      @evaluate_on.instance_variable_set(:@subflow_node_id, subflow_node_id)
      @evaluate_on.instance_variable_set(:@current_iteration, 0)
    end

    # Happy Scenario: Successfully clears subflow context data
    it 'should clear context data for subflow successfully' do
      expect(CloudAdapter::Storage).to receive(:delete).with(expected_file_name, S3_CONFIG[:bucket])
      expect(Rails.logger).to receive(:info).with("Clearing context data for subflow #{@workflow.id} on #{@evaluate_on.id}")

      @cleanup_helper.clear_context_data_for_subflow(@workflow)
    end

    # Happy Scenario: Creates ExecutionJobTracker with correct parameters for subflow
    it 'should create ExecutionJobTracker with correct parameters for subflow' do
      expect(Workflow::ExecutionJobTracker).to receive(:new).with(
        @evaluate_on,
        @workflow.id,
        { tracker_method: :clear_context_data }
      ).and_call_original

      @cleanup_helper.clear_context_data_for_subflow(@workflow)
    end

    # Happy Scenario: Calls clear_job_id after successful subflow deletion
    it 'should clear job_id after successful subflow deletion' do
      tracker = instance_double(Workflow::ExecutionJobTracker)
      allow(Workflow::ExecutionJobTracker).to receive(:new).and_return(tracker)
      allow(tracker).to receive(:load_job_id).and_return(execution_job_id)
      expect(tracker).to receive(:clear_job_id)

      @cleanup_helper.clear_context_data_for_subflow(@workflow)
    end

    # Edge Case: Raises exception when subflow_node_id is not present
    it 'should raise SubflowNodeIdNotFound when subflow_node_id is missing' do
      @evaluate_on.instance_variable_set(:@subflow_node_id, nil)

      expect do
        @cleanup_helper.clear_context_data_for_subflow(@workflow)
      end.to raise_error(
        Workflow::Exceptions::Subflow::SubflowNodeIdNotFound,
        "workflow: #{@workflow.id}, evaluate_on: #{@evaluate_on.id}"
      )
    end

    # Edge Case: Handles EOFError during subflow deletion
    it 'should handle EOFError during subflow deletion and still clear job_id' do
      eof_error = EOFError.new("Connection closed")
      allow(CloudAdapter::Storage).to receive(:delete).and_raise(eof_error)

      tracker = instance_double(Workflow::ExecutionJobTracker)
      allow(Workflow::ExecutionJobTracker).to receive(:new).and_return(tracker)
      allow(tracker).to receive(:load_job_id).and_return(execution_job_id)
      expect(tracker).to receive(:clear_job_id)

      expect(Rails.logger).to receive(:info).with(
        "Account: #{Account.current.id} EOFError on delete_object for #{expected_file_name}, error: #{eof_error.inspect}"
      )

      expect { @cleanup_helper.clear_context_data_for_subflow(@workflow) }.not_to raise_error
    end

    # Edge Case: Ensures clear_job_id is called even when subflow deletion fails
    it 'should ensure clear_job_id is called even when subflow CloudAdapter::Storage.delete raises exception' do
      allow(CloudAdapter::Storage).to receive(:delete).and_raise(StandardError.new("Unexpected error"))

      tracker = instance_double(Workflow::ExecutionJobTracker)
      allow(Workflow::ExecutionJobTracker).to receive(:new).and_return(tracker)
      allow(tracker).to receive(:load_job_id).and_return(execution_job_id)
      expect(tracker).to receive(:clear_job_id)

      expect { @cleanup_helper.clear_context_data_for_subflow(@workflow) }.to raise_error(StandardError)
    end

    # Edge Case: Validates subflow_node_id before proceeding with cleanup
    it 'should validate subflow_node_id exists before attempting cleanup' do
      @evaluate_on.instance_variable_set(:@subflow_node_id, nil)

      expect(CloudAdapter::Storage).not_to receive(:delete)
      expect(Workflow::ExecutionJobTracker).not_to receive(:new)

      expect do
        @cleanup_helper.clear_context_data_for_subflow(@workflow)
      end.to raise_error(Workflow::Exceptions::Subflow::SubflowNodeIdNotFound)
    end
  end

  describe 'integration with FunctionalDataUtil constants' do
    # Happy Scenario: Uses correct file name constants from FunctionalDataUtil
    it 'should use CONTEXT_DATA_FILE_NAME constant for workflow cleanup' do
      expected_file_name = Workflow::FunctionalDataUtil::CONTEXT_DATA_FILE_NAME % { job_id: execution_job_id }
      expect(CloudAdapter::Storage).to receive(:delete).with(expected_file_name, S3_CONFIG[:bucket])

      @cleanup_helper.clear_context_data_for_workflow(@workflow)
    end

    # Happy Scenario: Uses correct subflow file name constants from FunctionalDataUtil
    it 'should use CONTEXT_DATA_SUBFLOW_FILE_NAME constant for subflow cleanup' do
      @evaluate_on.instance_variable_set(:@subflow_node_id, subflow_node_id)
      @evaluate_on.instance_variable_set(:@current_iteration, 0)
      expected_file_name = Workflow::FunctionalDataUtil::CONTEXT_DATA_SUBFLOW_FILE_NAME % {
        evaluate_on_id: @evaluate_on.id,
        job_id: execution_job_id,
        subflow_node_id: subflow_node_id,
        iteration: 0
      }
      expect(CloudAdapter::Storage).to receive(:delete).with(expected_file_name, S3_CONFIG[:bucket])

      @cleanup_helper.clear_context_data_for_subflow(@workflow)
    end
  end

  describe 'logging behavior' do
    # Happy Scenario: Logs workflow cleanup initiation
    it 'should log workflow cleanup initiation with correct message' do
      expect(Rails.logger).to receive(:info).with(
        "Clearing context data for workflow #{@workflow.id} on #{@evaluate_on.id}"
      )

      @cleanup_helper.clear_context_data_for_workflow(@workflow)
    end

    # Happy Scenario: Logs subflow cleanup initiation
    it 'should log subflow cleanup initiation with correct message' do
      @evaluate_on.instance_variable_set(:@subflow_node_id, subflow_node_id)
      expect(Rails.logger).to receive(:info).with(
        "Clearing context data for subflow #{@workflow.id} on #{@evaluate_on.id}"
      )

      @cleanup_helper.clear_context_data_for_subflow(@workflow)
    end

    # Edge Case: Logs EOFError with account context for workflow
    it 'should log EOFError with account context for workflow cleanup' do
      eof_error = EOFError.new("S3 connection issue")
      allow(CloudAdapter::Storage).to receive(:delete).and_raise(eof_error)
      expected_file_name = Workflow::FunctionalDataUtil::CONTEXT_DATA_FILE_NAME % { job_id: execution_job_id }

      expect(Rails.logger).to receive(:info).with(
        "Account: #{Account.current.id} EOFError on delete_object for #{expected_file_name}, error: #{eof_error.inspect}"
      )

      @cleanup_helper.clear_context_data_for_workflow(@workflow)
    end

    # Edge Case: Logs EOFError with account context for subflow
    it 'should log EOFError with account context for subflow cleanup' do
      @evaluate_on.instance_variable_set(:@subflow_node_id, subflow_node_id)
      @evaluate_on.instance_variable_set(:@current_iteration, 0)
      eof_error = EOFError.new("S3 connection issue")
      allow(CloudAdapter::Storage).to receive(:delete).and_raise(eof_error)
      expected_file_name = Workflow::FunctionalDataUtil::CONTEXT_DATA_SUBFLOW_FILE_NAME % {
        evaluate_on_id: @evaluate_on.id,
        job_id: execution_job_id,
        subflow_node_id: subflow_node_id,
        iteration: 0
      }

      expect(Rails.logger).to receive(:info).with(
        "Account: #{Account.current.id} EOFError on delete_object for #{expected_file_name}, error: #{eof_error.inspect}"
      )

      @cleanup_helper.clear_context_data_for_subflow(@workflow)
    end
  end
end
