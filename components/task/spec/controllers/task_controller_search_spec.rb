# frozen_string_literal: true

require_relative('../spec_helper')
module Ticket
  RSpec.describe TasksController, type: :controller, v2_controller: true do
    routes { Task::Engine.routes }

    include(::Ticket::TicketTaskTestHelper)
    include(::Ticket::TicketsTestHelper)
    include TaskHelper

    let(:task) { Itil::ItTask.where(taskable_type: 'Helpdesk::Ticket', deleted: false).first || create_task(owner_id: @agent.id, taskable_id: create_ticket.id, taskable_type: 'Helpdesk::Ticket') }

    before_all do
      task_form_setup
    end

    before do
      setup
      @agent.make_current
      @account.itil_tasks.destroy_all
      allow_any_instance_of(Workspace).to(receive(:incident_enabled?).and_return(true))
      allow_any_instance_of(Helpdesk::Ticket).to(receive(:set_priority_matrix).and_return(true))
      allow_any_instance_of(Helpdesk::Ticket).to(receive(:ticket_type_inclusion).and_return(true))
      allow_any_instance_of(User).to(receive(:has_ticket_permission?).and_return(true))
    end

    before_all do
      RSpec::Mocks.with_temporary_scope do
        task_form_setup
        @account.itil_tasks.destroy_all
        allow_any_instance_of(Workspace).to(receive(:incident_enabled?).and_return(true))
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:set_priority_matrix).and_return(true))
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:ticket_type_inclusion).and_return(true))
        allow_any_instance_of(User).to(receive(:has_ticket_permission?).and_return(true))
        @account.ola_policies.destroy_all
        @account.features.customer_olas.create
      end
    end
    after do

      stub_public_api
    end
    def wrap_cname(params)
      { task: params }
    end
    def ticket
      create_ticket
    end
    def task
      (Itil::ItTask.where(taskable_type: 'Helpdesk::Ticket', deleted: false).first or create_ticket_task(owner_id: @agent.id, ticket_id: ticket.id))
    end

    def form
      @account.ticket_task_form
    end

    def task_form_setup
      form.destroy if form
      task_form = Account.current.safe_send('build_ticket_task_form', name: 'Ticket Task Form', fields: FormService::ItTaskFields.get_default_fields)
      task_form.save!
    end

    def field_class
      Itil::ItTaskFormField
    end

    it('private index with filter search falls back to db when search fails') do
      stub_private_api
      test_ticket = create_ticket
      task_a = create_ticket_task(owner_id: @agent.id, ticket_id: test_ticket.id, title: 'Test Task A')
      _task_b = create_ticket_task(owner_id: @agent.id, ticket_id: test_ticket.id, title: 'Test Task B')
      allow_any_instance_of(Ticket::TasksController).to(receive(:search_tasks).and_raise(StandardError.new('Search service unavailable')))
      get(:index, controller_params(q: 'Test', ticket_id: test_ticket.display_id, type: 'helpdesk_tickets', filter: 'autocomplete'))
      assert_response(200)
      response_body = JSON.parse(response.body)
      expect(response_body['tasks']).to(be_an(Array))
      task_titles = response_body['tasks'].map { |t| t['title'] }
      expect(task_titles).to(include(task_a.title))
    end

    describe 'get_task_es_param' do
      context 'when parent is a Ticket and user has manage_ticket_tasks privilege' do
        it 'does not include owner_id filter in freshquery' do
          stub_private_api
          test_ticket = ticket
          allow_any_instance_of(Ticket::TasksController).to(receive(:privilege?).with(:manage_ticket_tasks).and_return(true))

          query_handler = instance_double(::Search::V2::QueryHandler)
          allow(::Search::V2::QueryHandler).to(receive(:new).and_return(query_handler))
          allow(query_handler).to(receive(:query_results).and_return([]))

          get(:index, controller_params(q: 'test', ticket_id: test_ticket.display_id, type: 'helpdesk_tickets', filter: 'autocomplete'))

          expect(::Search::V2::QueryHandler).to have_received(:new) do |args|
            freshquery = args[:es_params][:freshquery]
            expect(freshquery).to include("taskable_type: 'Helpdesk::Ticket'")
            expect(freshquery).to include("taskable_id: #{test_ticket.id}")
            expect(freshquery).not_to include("owner_id: #{@agent.id}")
          end
        end
      end

      context 'when parent is a Ticket and user does not have manage_ticket_tasks privilege' do
        it 'includes owner_id filter in freshquery' do
          stub_private_api
          test_ticket = ticket
          allow_any_instance_of(Ticket::TasksController).to(receive(:privilege?).with(:manage_ticket_tasks).and_return(false))

          query_handler = instance_double(::Search::V2::QueryHandler)
          allow(::Search::V2::QueryHandler).to(receive(:new).and_return(query_handler))
          allow(query_handler).to(receive(:query_results).and_return([]))

          get(:index, controller_params(q: 'test', ticket_id: test_ticket.display_id, type: 'helpdesk_tickets', filter: 'autocomplete'))

          expect(::Search::V2::QueryHandler).to have_received(:new) do |args|
            freshquery = args[:es_params][:freshquery]
            expect(freshquery).to include("taskable_type: 'Helpdesk::Ticket'")
            expect(freshquery).to include("taskable_id: #{test_ticket.id}")
            expect(freshquery).to include("owner_id: #{@agent.id}")
          end
        end
      end
    end
  end
end
