require 'spec_helper'

describe DetachWorkflow do
  include TicketHelper
  include GroupHelper
  include WorkflowsHelper
  include NoteHelper

  setup :activate_authlogic

  before_all do
    ActsAsTenant.current_tenant = @account
    @account.features.workflow.create
  end

  it { is_expected.to be_processed_in :detach_workflow }

  describe "Ticket workflow execution" do

    before_all do
      log_in(@agent)
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST["ticket"]).destroy_all
    end

    before(:each) do
      @ticket_workflow= create_workflow({account_id: @account.id, module_id: Workflow::WF_MODULES_LIST["ticket"]})
      Workflow::ProcessExecution.clear
    end

    it "should execute workflow when notes is added" do
      params = {event_label: "note is added", node_label: "Set urgency as medium",
                performer: ApiWebhooks::Constants::PERFORMER_ANYONE,
                event: {"name": "note_type","value": "public"},
                action: {"name": "urgency","value": TicketConstants::URGENCY_KEYS_BY_TOKEN[:medium]}}
      update_workflow(@ticket_workflow,params)
      Sidekiq::Testing.inline! {
        @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN}, create_group(@account, {name: "Tickets"}))
        Current.wf_event_trigger_ids = nil
        note =  create_note({source: @test_ticket.source,
                             ticket_id: @test_ticket.id,
                             body: Faker::Lorem.paragraph,
                             user_id: @agent.id,
                            })
        note.save_note
        @test_ticket.notes.reload
      }
      expect(@test_ticket.reload.urgency).to be_eql(TicketConstants::URGENCY_KEYS_BY_TOKEN[:medium])

      Account.current.schema_less_tickets.find_by(ticket_id: @test_ticket.id).update(long_tc09: @ticket_workflow.id)

      DetachWorkflow.new.perform({event_ids: [@ticket_workflow.id], module_type: "ticket", current_user_id: @agent.id})
      shemaless_ticket = Account.current.schema_less_tickets.find_by(ticket_id: @test_ticket.id).reload
      expect(shemaless_ticket.long_tc09).to be_eql(nil)
    end

  end

end
