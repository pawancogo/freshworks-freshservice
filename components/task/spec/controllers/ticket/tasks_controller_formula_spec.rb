# frozen_string_literal: true

require_relative('../../spec_helper')

module Ticket
  RSpec.describe TasksController, type: :controller, v2_controller: true do
    routes { Task::Engine.routes }

    include(::Ticket::TicketTaskTestHelper)
    include TaskHelper
    include Itil::ItilModuleHelper
    include ControllerTestHelper

    before do
      setup
      @agent.make_current
    end

    describe '#compute_task_formula_values (ApiTasksConcern)' do
      it 'calls FieldHandler with TaskAdapter when formula fields exist' do
        task_form = double('task_form')
        adapter = double('adapter')
        allow(controller).to receive(:task_form).and_return(task_form)
        allow(controller).to receive(:params_hash).and_return({ custom_fields: { 'cf_text' => 'val' } })
        allow(controller).to receive(:cname).and_return(:task)
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new({ task: { custom_fields: { 'cf_text' => 'val' } } })
        )
        allow(FormService::Formula::Adapters::TaskAdapter).to receive(:new).and_return(adapter)
        allow(FormService::Formula::FieldHandler).to receive(:call)

        controller.send(:compute_task_formula_values)

        expect(FormService::Formula::FieldHandler).to have_received(:call).with(adapter: adapter, attributes: anything)
      end
    end

    describe '#build_task_params formula branch (ApiTasksConcern)' do
      it 'initializes custom_fields and computes formulas when formula fields present' do
        formula_field = double('formula_field', formula_field?: true, name: 'cf_formula_1')
        task_form = double('task_form', custom_fields: [formula_field], active_custom_fields: [])
        allow(controller).to receive(:task_form).and_return(task_form)
        allow(controller).to receive(:cname).and_return(:task)
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new({ task: { title: 'Test' } })
        )
        allow(controller).to receive(:attach_workspace_id_to_params)
        allow(controller).to receive(:compute_task_formula_values)

        controller.send(:build_task_params)

        expect(controller.params[:task][:custom_fields]).to eq({})
        expect(controller).to have_received(:compute_task_formula_values)
      end

      it 'skips formula computation when no formula fields exist' do
        text_field = double('text_field', formula_field?: false, name: 'cf_text_1')
        task_form = double('task_form', custom_fields: [text_field], active_custom_fields: [])
        allow(controller).to receive(:task_form).and_return(task_form)
        allow(controller).to receive(:cname).and_return(:task)
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new({ task: { title: 'Test' } })
        )
        allow(controller).to receive(:attach_workspace_id_to_params)

        expect(controller).not_to receive(:compute_task_formula_values)
        controller.send(:build_task_params)
      end
    end
  end
end
