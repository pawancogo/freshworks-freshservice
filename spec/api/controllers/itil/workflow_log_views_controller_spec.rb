# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Itil::WorkflowLogViewsController, type: :controller, v2_controller: true do
  LOG_COLUMNS = { columns: ({ ts: 1, source: 2, source_type: 3, workflow_title: 4, status: 5, node_label: 7, id: 8, message: 9 }), frozen_columns: ([]) }
  before do
    setup
    common_setup
  end
  def common_setup
    Account.current.enable_workflow_apps!
    Account.current.features.workflow.create
    get_admin.make_current
  end
  it "save column with additional params" do
    params_hash = { columns: ({ ts: 1, source: 2, source_type: 3, workflow_title: 4, status: 5, node_label: 7, id: 8, message: 9, node_details: 10, workflow_id: 11, system_message: 12 }), frozen_columns: ([]) }
    post(:save, construct_params(params_hash))
    assert_response(400)
  end
  it "save column with frozen columns" do
    params_hash = { columns: ({ ts: 1, source: 2, source_type: 3, workflow_title: 4, status: 5, node_label: 7, id: 8, message: 9 }), frozen_columns: ["ts"].to_json, sort: ({ column_name: "ts", order: "desc" }) }
    post(:save, construct_params(params_hash))
    assert_response(200)
  end
  it "save column without frozen columns" do
    params_hash = { columns: ({ ts: 1, source: 2, source_type: 3, workflow_title: 4, status: 5, node_label: 7, id: 8, message: 9 }), frozen_columns: nil, sort: ({ column_name: "ts", order: "desc" }) }
    post(:save, construct_params(params_hash))
    assert_response(200)
  end
  it "save column customizer success" do
    params_hash = LOG_COLUMNS
    post(:save, construct_params(params_hash))
    assert_response(200)
  end
  it "save column customizer failure" do
    params_hash = { columns: ({ timestamp: 1 }), frozen_columns: ([]) }
    post(:save, construct_params(params_hash))
    assert_response(400)
  end
  it 'save column customizer failure when columns exceed TABLE_COLUMN_LIMITS' do
    params_hash = { columns: { ts: 1, source: 2, source_type: 3, workflow_title: 4, status: 5, node_label1: 6, node_label: 7, id: 8, message: 9, test: 10, extra: 11, overflow: 12 }, frozen_columns: [] }
    post :save, params: construct_params(params_hash)[:params]
    assert_response(400)
  end
  it "save sort desc success" do
    params_hash = { sort: ({ column_name: "ts", order: "desc" }) }
    post(:save_sort, construct_params(params_hash))
    assert_response(200)
  end
  it "save sort asc success" do
    params_hash = { sort: ({ column_name: "ts", order: "asc" }) }
    post(:save_sort, construct_params(params_hash))
    assert_response(200)
  end
  it "without temp feature" do
    Account.current.features.workflow.destroy
    params_hash = LOG_COLUMNS
    post(:save, construct_params(params_hash))
    Account.current.features.workflow.create
    assert_response(403)
  end
  it "without personalised value save sort" do
    User.current.wf_log_personalised_columns_view&.destroy
    params_hash = { sort: ({ column_name: "ts", order: "asc" }) }
    post(:save_sort, construct_params(params_hash))
    assert_response(200)
  end

  context 'exec_logs_loading cases' do
    it 'exec_logs_loading - save_sort' do
      User.current.wf_log_personalised_columns_view&.destroy
      params_hash = { sort: ({ column_name: 'ts', order: 'asc' }) }
      post :save_sort, params: construct_params(params_hash)[:params]
      assert_response(200)
    end

    it 'exec_logs_loading - save column with additional params' do
      User.current.wf_log_personalised_columns_view&.destroy
      params_hash = { columns: ({ ts: 1, source: 2, source_type: 3, workflow_title: 4, status: 5, node_label: 7, id: 8, workflow_id: 9 }), frozen_columns: ([]) }
      post :save, params: construct_params(params_hash)[:params]
      assert_response(200)
    end

    it 'exec_logs_loading - validation for save column with additional params should fail' do
      params_hash = { columns: ({ ts: 1, source: 2, source_type: 3, workflow_title: 4, status: 5, node_label: 7, id: 8, message: 9, test: 10 }), frozen_columns: ([]) }
      post :save, params: construct_params(params_hash)[:params]
      assert_response(400)
    end
  end
end
