require Rails.root.join('components/ticket/spec/spec_helper.rb')

module Ticket::Search
  RSpec.describe TicketsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::Ticket::TicketsTestHelper)
    include APIAuthHelper

    setup :activate_authlogic

    before do
      @account.reload
      request.host = @account.full_domain
      http_login(@agent)
    end
    def wrap_cname(params = {})
      { :ticket => params }
    end

    def ticket_params_hash
      cc_emails = [Faker::Internet.email, Faker::Internet.email]
      subject = Faker::Lorem.words(number: 10).join(" ")
      description = Faker::Lorem.paragraph
      email = Faker::Internet.email
      tags = [Faker::Name.name, Faker::Name.name]
      params_hash = { :email => email, :cc_emails => cc_emails, :description => description, :subject => subject, :priority => 2, :status => 3, :type => "Incident", :responder_id => @agent.id, :source => 1, :tags => tags, :due_by => 14.days.since.iso8601, :fr_due_by => 1.day.since.iso8601 }
      params_hash
    end
    it("ticket index view with search response") do
      begin
        (stub_private_api
        Account.current.tickets.where(:source => TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts]).destroy_all
        create_ticket(ticket_params_hash.merge(:source => TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts]))
        query_term = "source:#{TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts]}".to_json
        fql_response = Freshquery::Response.new(true, query_term)
        alert_tickets = Account.current.tickets.where(:source => TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts])
        fql_response.items = alert_tickets
        allow_any_instance_of(Freshquery::Builder).to(receive(:response).and_return(fql_response))
        get(:index, controller_params(:query => query_term, :include => "requester"))
        expect(200).to(eq(response.status))
        res = JSON.parse(response.body)
        expect(alert_tickets.size).to(eq(res["total"]))
        expect(alert_tickets.last.display_id).to(eq(res["results"].last["id"])))
      ensure

        stub_public_api
      end
    end
  end
end
