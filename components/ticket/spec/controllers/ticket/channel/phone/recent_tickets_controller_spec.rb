require Rails.root.join('components/ticket/spec/spec_helper.rb')

module Ticket::Channel
  module Phone
    RSpec.describe RecentTicketsController, type: :controller, v2_controller: true do
      routes { Ticket::Engine.routes }
      include(::Ticket::TicketsTestHelper)
      include PhoneControllerTestHelper

      before do
        setup
        unless @account.freshcaller_account.present? then
          @account.installed_applications.build(:application => freshcaller_application, :configs => ({ :domain_name => Faker::Internet.url, :account_id => @account.id, :email => Faker::Internet.email })).save
        end
        create_agent
        set_fc_authentication
      end
      it("index with requester id multiple tickets") do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_groups_by_scope).and_return(all: ({ ws: ([Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]) })))
        user = add_new_user(@account)
        5.times { create_ticket(:requester_id => user.id) }
        get(:index, controller_params(:requester_id => user.id))
        assert_response(200)
        expect(JSON.parse(response.body)["tickets"].size).to(eq(5))
      end
      it("index with invalid requester id") do
        get(:index, controller_params(:requester_id => 9999999))
        assert_response(400)
      end
      it("index with requester id to include necessary fields") do
        allow_any_instance_of(User).to(receive(:privileged_workspaces_groups_by_scope).and_return(all: ({ ws: ([Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]) })))
        user = add_new_user(@account)
        new_ticket = create_ticket(:requester_id => user.id)
        get(:index, controller_params(:requester_id => user.id))
        assert_response(200)
        parsed_response = JSON.parse(response.body)["tickets"]
        expect(parsed_response.size).to(eq(1))
        parsed_ticket = parsed_response.first
        expect(parsed_ticket["id"]).to(eq(new_ticket.display_id))
        expect(parsed_ticket["type"]).to(eq(new_ticket.ticket_type))
        expect(parsed_ticket["subject"]).to(eq(new_ticket.subject))
        expect(parsed_ticket["deleted"]).to(eq(new_ticket.deleted))
        expect(parsed_ticket["created_at"]).to(eq(new_ticket.created_at.utc.iso8601))
        expect(parsed_ticket["updated_at"]).to(eq(new_ticket.updated_at.utc.iso8601))
      end

      def create_ticket(options = {})
        @ticket = @account.tickets.build(options.merge(source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone]))
        @ticket.save!
        @ticket
      end

      after { @fc_user&.destroy }
    end
  end
end
