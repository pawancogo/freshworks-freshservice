# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Problem::TicketsController, type: :controller, v2_controller: true do
  routes { Problem::Engine.routes }

  include Itil::ProblemHelper
  include GroupHelper
  include TicketHelper
  include Itil::ItilModuleHelper
  include WorkspacesHelper
  include WorkspaceHelper
  include Itil::ModulesAssociationHelper

  before(:each) do
    setup
    stub_private_api
  end

  def wrap_cname(params)
    { ticket: params }
  end

  let(:ticket) { create_ticket }

  describe '#associate' do
    context 'copilot analytics' do
      it 'should send copilot analytics and user has copilot abilities' do
        allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(true)

        ticket_two = create_ticket
        test_problem = create_problem

        expect(Freddy::GenerativeAi::PushToCentral).to receive(:new).with(
          model_properties: hash_including(
            id: @agent.id,
            feature_type: 'Similar Ticket Suggester',
            action: 'associate_problem',
            module_id: test_problem.id,
            module_name: 'Problem',
            copilot_usage_workspace: test_problem.workspace_id
          )
        ).and_return(double(call: nil))

        put :associate, construct_params({ problem_id: test_problem.display_id, type: 'itil_problems' }, { item_ids: [ticket.display_id, ticket_two.display_id], handle_partial_failure: true })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should not send copilot analytics when user does not have copilot abilities' do
        allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(false)

        ticket_two = create_ticket
        test_problem = create_problem

        expect(Freddy::GenerativeAi::PushToCentral).not_to receive(:new)

        put :associate, construct_params({ problem_id: test_problem.display_id, type: 'itil_problems' }, { item_ids: [ticket.display_id, ticket_two.display_id], handle_partial_failure: true })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should handle errors when PushToCentral raises an exception' do
        allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(true)

        ticket_two = create_ticket
        test_problem = create_problem

        push_to_central_instance = double('PushToCentral')
        allow(Freddy::GenerativeAi::PushToCentral).to receive(:new).and_return(push_to_central_instance)
        allow(push_to_central_instance).to receive(:call).and_raise(StandardError.new('Network error'))

        expect(Rails.logger).to receive(:error).with('Failed to send similar ticket analytics: Network error')

        put :associate, construct_params({ problem_id: test_problem.display_id, type: 'itil_problems' }, { item_ids: [ticket.display_id, ticket_two.display_id], handle_partial_failure: true })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end
    end
  end
end
