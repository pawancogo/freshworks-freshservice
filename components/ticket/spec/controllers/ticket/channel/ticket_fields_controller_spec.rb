require Rails.root.join('components/ticket/spec/spec_helper.rb')

module Ticket::Channel
  RSpec.describe TicketFieldsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::ServiceBot::AuthHelper)
    include(::ServiceBot::ServiceBotHelper)
    before do
      setup
      @account.features.virtual_agent.create
      stub_private_api
      @controller.request.env["HTTP_AUTHORIZATION"] = auth_token
      @index_keys = ["domain", "supported_in_channel", "ticket_fields"]
    end
    def request_params
      { :version => "_", :format => :json }
    end
    it("index for requester") do
      allow_any_instance_of(Ticket::Channel::TicketFieldsController).to(receive(:validate_filter_params).and_return(true))
      allow_any_instance_of(Account).to(receive(:complex_incident_form?).and_return(true))
      allow_any_instance_of(Itil::Approval).to(receive(:portal_host).and_return(@account.main_portal.host))
      requester = add_new_user(@account)
      set_run_as_user(requester.email)
      get(:index, construct_params(:required => true))
      assert_response(:ok)
      expect(@index_keys).to(eq(JSON.parse(response.body).keys))

    end
    it("index for agent") do
      allow_any_instance_of(Account).to(receive(:complex_incident_form?).and_return(true))
      allow_any_instance_of(Ticket::Channel::TicketFieldsController).to(receive(:validate_filter_params).and_return(true))
      agent = add_test_agent(@account)
      set_run_as_user(agent.email)
      get(:index, construct_params(:required => true))
      assert_response(:ok)
      expect(@index_keys).to(eq(JSON.parse(response.body).keys))

    end
    it("index complex form") do
      allow_any_instance_of(Ticket::Channel::TicketFieldsController).to(receive(:validate_filter_params).and_return(true))
      allow_any_instance_of(Account).to(receive(:complex_incident_form?).and_return(true))
      agent = add_test_agent(@account)
      set_run_as_user(agent.email)
      get(:index, construct_params(:required => true))
      assert_response(:ok)
      expect(false).to(eq(JSON.parse(response.body)["supported_in_channel"]))


    end
  end
end
