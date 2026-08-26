# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Admin::TicketWorkflowsController, type: :controller do
  setup :activate_authlogic
  include WorkflowsHelper
  include WorkspaceHelper

  let(:ticket_module_id) { Workflow::WF_MODULES_LIST['ticket'] }
  let(:workspace_id) { Workspace.current.display_id }

  before_all do
    @account = Account.fetch_by_id(@account.id).make_current
    ActsAsTenant.current_tenant = @account
    @account.features.workflow.create unless @account.features_included?(:workflow)
  end

  before(:each) do
    @agent.make_current
    @account = Account.fetch_by_id(@account.id).reload.make_current
    ActsAsTenant.current_tenant = @account
    login_admin
  end

  describe '#reorder_list' do
    before(:each) { @account.all_workflows.where(module_id: ticket_module_id).destroy_all }

    def build_two_inactive_event_workflows
      first = create_workflow(
        account_id: @account.id,
        module_id: ticket_module_id,
        workflow_type: Workflow::TYPES[:event_based],
        status: Workflow::STATES[:inactive]
      )
      first.update_columns(position: 1)
      second = create_workflow(
        account_id: @account.id,
        module_id: ticket_module_id,
        workflow_type: Workflow::TYPES[:event_based],
        status: Workflow::STATES[:inactive]
      )
      second.update_columns(position: 2)
      [first.reload, second.reload]
    end

    it 'persists positions with blank reorderedItems' do
      wf_first, wf_second = build_two_inactive_event_workflows

      put :reorder_list, params: {
        reorderlist: { wf_first.id.to_s => 2, wf_second.id.to_s => 1 }.to_json,
        initialItemsPosition: { wf_first.id.to_s => 1, wf_second.id.to_s => 2 }.to_json,
        reorderedItems: '',
        workspace_id: workspace_id
      }, format: :html

      expect(response).to have_http_status(:redirect)
      expect(wf_first.reload.position).to eq(2)
      expect(wf_second.reload.position).to eq(1)
    end
  end

  # SimpleCov :main uses branch coverage — line 52 `save if new_p.present?` needs both modifier branches.
  describe 'Helpdesk::ReorderUtility#compare_and_reorder' do
    before(:each) do
      allow(Account).to receive_message_chain(:current, :v2_prod?).and_return(false)
    end

    def reorder_utility_host(rows, raw_params)
      Class.new do
        include Helpdesk::ReorderUtility

        def initialize(rows, raw)
          @rows = rows
          @params = ActionController::Parameters.new(raw)
        end

        attr_reader :params, :rows

        alias_method :reorder_scoper, :rows

        def clear_reorder_cache(_items); end

        def reorder_redirect_url
          '/reorder_done'
        end

        def redirect_to(*_args); end

        def head(*_args); end

        def respond_to(*_args)
          collector = Class.new do
            def html
              yield
            end

            def js
              yield
            end
          end.new
          yield collector
        end
      end.new(rows, raw_params)
    end

    let(:reorder_row_class) do
      Class.new do
        attr_accessor :id, :position, :frontend_positions

        def initialize(id, position)
          @id = id
          @position = position
        end

        def save
          true
        end
      end
    end

    it 'saves when reorderedItems is blank and new_p is present' do
      row_one = reorder_row_class.new(1, 1)
      row_two = reorder_row_class.new(2, 2)
      host = reorder_utility_host(
        [row_one, row_two],
        {
          'reorderlist' => { '1' => 2, '2' => 1 }.to_json,
          'initialItemsPosition' => { '1' => 1, '2' => 2 }.to_json,
          'reorderedItems' => ''
        }
      )
      allow(host).to receive(:enqueue_reverse_sync)
      expect(row_one).to receive(:save).once.and_call_original
      expect(row_two).to receive(:save).once.and_call_original

      host.compare_and_reorder

      expect(row_one.position).to eq(2)
      expect(row_two.position).to eq(1)
    end

    it 'does not save when new_p is blank' do
      row_one = reorder_row_class.new(1, 1)
      row_two = reorder_row_class.new(2, 2)
      host = reorder_utility_host(
        [row_one, row_two],
        {
          'reorderlist' => { '1' => 2 }.to_json,
          'initialItemsPosition' => { '1' => 1, '2' => 2 }.to_json,
          'reorderedItems' => ''
        }
      )
      allow(host).to receive(:enqueue_reverse_sync)
      expect(row_one).to receive(:save).once.and_call_original
      expect(row_two).not_to receive(:save)

      host.compare_and_reorder

      expect(row_one.position).to eq(2)
      expect(row_two.position).to be_nil
    end
  end
end
