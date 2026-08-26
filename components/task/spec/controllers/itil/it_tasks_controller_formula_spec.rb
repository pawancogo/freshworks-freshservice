# frozen_string_literal: true

require_relative '../../spec_helper'

describe Itil::ItTasksController, type: :controller do
  include TicketHelper
  include RolesHelper
  include GroupHelper
  include TaskHelper
  include Itil::ItilModuleHelper
  include Itil::ChangeHelper

  setup :activate_authlogic

  before_all { @agent = add_test_agent(@account, { role: @account.roles.find_by(name: 'IT Agent')&.id }) }
  before(:each) { log_in(@agent) }

  describe '#compute_formula_field_values' do
    it 'calls FieldHandler with TaskAdapter when custom_field params present' do
      task_form = double('task_form')
      adapter = double('adapter')
      allow(controller).to receive(:params).and_return(
        ActionController::Parameters.new({ it_task: { custom_field: { cf_text: 'val' } }, module: 'tickets' })
      )
      allow(controller).to receive(:get_module_name).and_return('ticket')
      allow(controller).to receive(:current_account).and_return(@account)
      allow(@account).to receive(:send).with('ticket_task_form').and_return(task_form)
      allow(FormService::Formula::Adapters::TaskAdapter).to receive(:new).with(task_form, task_params: anything).and_return(adapter)
      allow(FormService::Formula::FieldHandler).to receive(:call)

      controller.send(:compute_formula_field_values)

      expect(FormService::Formula::FieldHandler).to have_received(:call).with(adapter: adapter, attributes: anything)
    end
  end
end
