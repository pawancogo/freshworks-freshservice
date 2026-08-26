require_relative '../../../../spec_helper'

module Ticket::Channel::Freshdesk
  RSpec.describe TicketsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::FdIntegrationHelper)
    include(::Ticket::RequestedItemsTestHelper)
    include(::Ticket::TicketFieldsTestHelper)
    include WorkspaceHelper
    before do
      setup
      stub_private_api
      installed_application = Integrations::Application.install_or_update("freshdesk", @account.id, {})
      Integrations::IntegratedResource.where(:account_id => @account.id, :installed_application_id => installed_application.id).destroy_all
      @ticket_req = Faker::Internet.email
      @controller.request.env["HTTP_AUTHORIZATION"] = auth_token
      @controller.request.headers["run-as-user"] = @ticket_req
      @controller.request.headers["Accept-Language"] = "en"
    end
    def request_params
      { :version => "_", :format => :json }
    end
    def wrap_cname(params)
      { :ticket => params }
    end
    it("create ticket") do
      ticket_params = { email: @ticket_req, subject: Faker::Lorem.characters(number: 200), description: Faker::Lorem.characters(number: 300), fd_ticket_id: Random.rand(1..998) }
      post(:create, construct_params(ticket_params))
      assert_response(201)
      ticket_response = JSON.parse(response.body)
      match_json(ticket_pattern(ticket_response))
    end
    it('create ticket without custom fields') do
      ticket_params = { email: (@ticket_req), subject: Faker::Lorem.characters(number: 200), description: Faker::Lorem.characters(number: 300), fd_ticket_id: Random.rand(1..998) }
      Account.current.ticket_fields.each { |tf| tf.destroy! unless tf.is_default_field? }
      Account.current.clear_ticket_fields_from_cache
      post(:create, construct_params(ticket_params))
      assert_response(201)
      ticket_response = JSON.parse(response.body)
      match_json(ticket_pattern(ticket_response))
    end
    it("ticket create with custom number datatype as string") do
      begin
        custom_num_field = create_custom_field(Faker::Lorem.word, 'number')
        params = { email: @ticket_req, subject: Faker::Lorem.characters(number: 200), description: Faker::Lorem.characters(number: 300), fd_ticket_id: Random.rand(1..998) }
        params.merge!(:custom_fields => ({ :"#{custom_num_field.field_display_name}" => "1234567890" }))
        post(:create, construct_params(params))
        assert_response(400)
        response_data = parse_response(response.body)["errors"]
        error_hash = response_data.detect do |h|
          (h["field"] == custom_num_field.field_display_name)
        end
        expect(error_hash['message']).to(eq('The value provided is of type String.It should be of type Integer'))
      ensure
        custom_num_field.destroy
      end
    end
    it("ticket create with custom number") do
      begin
        custom_num_field = create_custom_field(Faker::Lorem.word, 'number')
        params = { email: @ticket_req, subject: Faker::Lorem.characters(number: 200), description: Faker::Lorem.characters(number: 300), fd_ticket_id: Random.rand(1..998) }
        params.merge!(:custom_fields => ({ :"#{custom_num_field.field_display_name}" => 1234567890 }))
        post(:create, construct_params(params))
        assert_response(201)
        response_data = parse_response(response.body)["ticket"]
        tkt = @account.tickets.find_by(:display_id => response_data["id"])
        expect(tkt.custom_field[custom_num_field.name]).to(eq(1234567890))
        expect(false).to(eq(response_data.key?('custom_fields')))
      ensure
        custom_num_field.destroy
      end
    end
    it("ticket update with custom number datatype as string") do
      begin
        custom_num_field = create_custom_field(Faker::Lorem.word, 'number')
        tkt = @account.tickets.last
        put(:update, construct_params(:id => tkt.display_id, :custom_fields => ({ :"#{custom_num_field.field_display_name}" => "1234567890" })))
        assert_response(400)
        response_data = parse_response(response.body)["errors"]
        error_hash = response_data.detect do |h|
          (h["field"] == custom_num_field.field_display_name)
        end
        expect(error_hash['message']).to(eq('The value provided is of type String.It should be of type Integer'))
      ensure
        custom_num_field.destroy
      end
    end
    it("ticket update with custom number") do
      begin
        custom_num_field = create_custom_field(Faker::Lorem.word, 'number')
        tkt = @account.tickets.last
        put(:update, construct_params(:id => tkt.display_id, :custom_fields => ({ :"#{custom_num_field.field_display_name}" => 1234567890 })))
        assert_response(200)
        response_data = parse_response(response.body)["ticket"]
        expect(false).to(eq(response_data.key?('custom_fields')))
        expect(tkt.reload.custom_field[custom_num_field.name]).to(eq(1234567890))
      ensure
        custom_num_field.destroy
      end
    end
    it("create ticket without runas user") do
      @controller.request.headers["run-as-user"] = nil
      ticket_params = { email: @ticket_req, subject: Faker::Lorem.characters(number: 200), description: Faker::Lorem.characters(number: 300), fd_ticket_id: Random.rand(1..998) }
      post(:create, construct_params(ticket_params))
      assert_response(201)
    end
    it("create ticket validation error") do
      ticket_params = { subject: Faker::Lorem.characters(number: 200), description: Faker::Lorem.characters(number: 300), fd_ticket_id: Random.rand(1..998) }
      post(:create, construct_params(ticket_params))
      assert_response(400)
      match_json([bad_request_error_pattern("requester_id", :fill_a_mandatory_field, :field_names => "requester_id, phone, email")])
    end
    it("ticket show") do
      get(:show, controller_params(:id => @account.tickets.visible.last.display_id))
      assert_response(200)
      ticket_response = JSON.parse(response.body)
      match_json(ticket_pattern(ticket_response))
    end
    it("get requested items") do
      sr_ticket_id = create_service_request
      get(:requested_items, controller_params(:id => sr_ticket_id))
      assert_response(200)
      request_response = JSON.parse(response.body)
      match_json(requested_items_pattern(request_response))
    end
    it('should throw 401 if the authorization header is not present') do
      sr_ticket_id = create_service_request
      @controller.request.env['HTTP_AUTHORIZATION'] = ''
      get(:requested_items, controller_params(id: sr_ticket_id))
      assert_response(401)
    end
    it("get fd ticket info") do
      ticket_params = ticket_params_hash_with_fd
      ticket = create_ticket_with_fd(ticket_params, @create_group)
      req_client = FdIntegrationHelper::Response.new('')
      req_client.status = 200
      fd_sub = Faker::Lorem.characters(number: 200)
      fd_desc = Faker::Lorem.characters(number: 300)
      data = { :cc_emails => ([]), :fwd_emails => ([]), :reply_cc_emails => ([]), :ticket_cc_emails => ([]), :fr_escalated => false, :spam => false, :email_config_id => nil, :group_id => 5924296, :priority => 1, :requester_id => 48014164320, :responder_id => nil, :source => 1, :company_id => nil, :status => 2, :subject => fd_sub, :association_type => nil, :support_email => nil, :to_emails => nil, :product_id => nil, :id => 7, :type => "Refunds and Returns", :due_by => "2021-09-24T16:00:00Z", :fr_due_by => "2021-09-22T16:00:00Z", :is_escalated => false, :description => fd_desc, :description_text => fd_desc, :custom_fields => ({ :cf_adsad => nil }), :created_at => "2021-09-22T04:41:04Z", :updated_at => "2021-09-24T20:02:22Z", :tags => ([]), :attachments => ([]), :import_id => nil, :ticket_id => 28330325, :deleted => false, :source_additional_info => nil, :requester => ({ :id => 48014164320, :name => "Matt Rogers", :email => "matt.rogers@freshdesk.com", :mobile => nil, :phone => nil }), :stats => ({ :agent_respond_at => "2021-09-22T14:03:36Z", :requester_responded_at => nil, :first_responded_at => "2021-09-22T11:16:21Z", :status_updated_at => "2021-09-22T04:41:04Z", :reopened_at => nil, :resolved_at => nil, :closed_at => nil, :pending_since => nil, :first_assigned_at => "2021-09-22T11:16:21Z", :assigned_at => "2021-09-22T11:16:21Z", :sla_timer_stopped_at => nil, :avg_response_time_by_bhrs => 0.0, :resolution_time_by_bhrs => nil, :on_state_time => 0, :inbound_count => 1, :outbound_count => 3, :group_escalated => false, :first_resp_time_by_bhrs => 0, :avg_response_time => 23717.0, :resolution_time_updated_at => "2021-09-22T04:41:22Z" }), :nr_due_by => nil, :nr_escalated => false, :responder => ({ :name => nil }), :resolved_properties => ({ :status_name => "Open", :priority_name => "Low", :source_name => "Email", :group_name => "Billing" }), :meta => ({ :field_info => ([{ :name => "email", :label => "Search a requester", :displayed_to_customers => true }, { :name => "subject", :label => "Subject", :displayed_to_customers => true }, { :name => "type", :label => "Type", :displayed_to_customers => true }, { :name => "source", :label => "Source", :displayed_to_customers => true }, { :name => "status", :label => "Status", :displayed_to_customers => true }, { :name => "priority", :label => "Priority", :displayed_to_customers => true }, { :name => "group_id", :label => "Group", :displayed_to_customers => true }, { :name => "responder_id", :label => "Agent", :displayed_to_customers => true }, { :name => "product_id", :label => "Product", :displayed_to_customers => true }, { :name => "description", :label => "Description", :displayed_to_customers => true }, { :name => "cf_adsad", :label => "adsad", :displayed_to_customers => true }, { :name => "company", :label => "Company", :displayed_to_customers => true }]) }) }
      req_client.body = data.deep_stringify_keys
      params = { :id => ticket.display_id }
      allow_any_instance_of(FreshRequest::Client).to(receive(:get).and_return(FreshRequest::Response.new(req_client)))
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      get(:ticket_freshdesk, controller_params(params))
      request_response = JSON.parse(response.body)
      match_json(fd_tkt_summary(request_response, params))
      params[:ember_api] = true
      config = Account.current.freshdesk_account.configs
      config[:inputs][:fd_conversation_visibility] = "ALL"
      Account.current.freshdesk_account.configs = config
      Account.current.freshdesk_account.save
      allow_any_instance_of(FreshRequest::Client).to(receive(:get).and_return(FreshRequest::Response.new(req_client)))
      get(:ticket_freshdesk, controller_params(params))

      request_response = JSON.parse(response.body)
      match_json(ember_fd_tkt_summary(request_response, params))
    end
    it('should throw 403 error on getting FD ticket if the user is not having access to FS ticket') do
      ticket_params = ticket_params_hash_with_fd
      ticket = create_ticket_with_fd(ticket_params, @create_group)
      @controller.request.env['HTTP_AUTHORIZATION'] = ''
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
      get(:ticket_freshdesk, controller_params(id: ticket.display_id))
      assert_response(403)
    end
    it("get fd ticket info error") do
      ticket_params = ticket_params_hash_with_fd
      ticket = create_ticket_with_fd(ticket_params, @create_group)
      req_client = FdIntegrationHelper::Response.new('')
      req_client.status = 400
      req_client.body = { :message => "ERROR" }
      allow_any_instance_of(FreshRequest::Client).to(receive(:get).and_return(FreshRequest::Response.new(req_client)))
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      get(:ticket_freshdesk, controller_params(:id => ticket.display_id))
      match_json([bad_request_error_pattern("message", :error_in_fetching_fd_ticket, :code => "invalid_value")])
    end
    it("get fd ticket info no fd ticket") do
      ticket_params = ticket_params_hash_with_fd
      ticket_params.delete(:fd_ticket_id)
      ticket = create_ticket_with_fd(ticket_params, @create_group)
      get(:ticket_freshdesk, controller_params(:id => ticket.display_id))
      match_json([bad_request_error_pattern("message", :error_in_fetching_fd_ticket, :code => "operation_not_allowed")])
    end
    it("get fd ticket info raise exception") do
      ticket_params = ticket_params_hash_with_fd
      ticket = create_ticket_with_fd(ticket_params, @create_group)
      expect_any_instance_of(FreshRequest::Client).to receive(:get).and_raise(ArgumentError)
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      get(:ticket_freshdesk, controller_params(:id => ticket.display_id))
      assert_response(500)
      match_json(:message => "We're sorry, but something went wrong.")
    end
    it("get form fields") do
      get(:api_form_fields, controller_params(:type => "ticket"))
      assert_response(200)
      JSON.parse(response.body)
    end
    describe '#force_jwt_auth?' do
      context 'when channel_api_jwt_enforced? is true' do
        before do
          allow(@controller).to receive(:channel_api_jwt_enforced?).and_return(true)
        end

        it 'delegates to super (base class behavior)' do
          expect(@controller.safe_send(:force_jwt_auth?)).to eq(false)
        end
      end

      context 'when channel_api_jwt_enforced? is false (legacy flow)' do
        before do
          allow(@controller).to receive(:channel_api_jwt_enforced?).and_return(false)
        end

        it 'forces JWT auth for non-excepted actions' do
          allow(@controller).to receive(:action_name).and_return('non_excepted_action')
          expect(@controller.safe_send(:force_jwt_auth?)).to be true
        end

        it 'does not force JWT auth for excepted actions' do
          excepted_action = ::Freshdesk::Constants::USER_SESSION_ACTIONS.first
          allow(@controller).to receive(:action_name).and_return(excepted_action)
          expect(@controller.safe_send(:force_jwt_auth?)).to be false
        end
      end
    end

    it("create with invalid fd id") do
      ticket_params = { email: @ticket_req, subject: Faker::Lorem.characters(number: 200), description: Faker::Lorem.characters(number: 300), fd_ticket_id: Random.rand(1..998) }
      post(:create, construct_params(ticket_params))
      assert_response(201)
      post(:create, construct_params(ticket_params))
      assert_response(400)
      match_json([bad_request_error_pattern("fd_ticket_id", :invalid_freshdesk_ticket, :code => :invalid_value)])
    end
    it("update with invalid fd id") do
      fd_ticket_id = Random.rand(1..998)
      fd_ticket_id1 = Random.rand(1..998)
      ticket_params = { email: @ticket_req, subject: Faker::Lorem.characters(number: 200), description: Faker::Lorem.characters(number: 300), fd_ticket_id: fd_ticket_id }
      post(:create, construct_params(ticket_params))
      assert_response(201)
      post(:create, construct_params(ticket_params.merge(fd_ticket_id: fd_ticket_id1)))
      assert_response(201)
      ticket_update_param = { :subject => Faker::Lorem.characters(number: 200), :fd_ticket_id => fd_ticket_id }
      put(:update, construct_params({ id: Helpdesk::Ticket.second.display_id }, ticket_update_param))
      assert_response(400)
      match_json([bad_request_error_pattern("fd_ticket_id", :invalid_freshdesk_ticket, :code => :invalid_value)])
    end
    it("ticket destroy") do
      ticket_params = { email: @ticket_req, subject: Faker::Lorem.characters(number: 200), description: Faker::Lorem.characters(number: 300), fd_ticket_id: Random.rand(1..998) }
      post(:create, construct_params(ticket_params))
      ticket = @account.tickets.visible.last
      delete(:destroy, construct_params(:id => ticket.display_id))
      assert_response(204)
      expect((Helpdesk::Ticket.find_by(:display_id => ticket.display_id).deleted == true)).to(be_truthy)
    end
    it("create ticket with attachments fd integration") do
      file_name = "image.gif"
      test_file = ActionDispatch::Http::UploadedFile.new(:filename => +file_name, :tempfile => File.new("#{Rails.root}/spec/fixtures/files/#{file_name}"))
      ticket_params = { email: @ticket_req, subject: Faker::Lorem.characters(number: 200), description: Faker::Lorem.characters(number: 300), fd_ticket_id: Random.rand(1..998), attachments: [test_file] }
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      post(:create, construct_params(ticket_params))
      assert_response(201)
      result = parse_response(response.body)
      expect(result["ticket"]["attachments"].length).to(be_truthy)
      expect(result["ticket"]["attachments"][0]["name"]).to(be_truthy)
    end
    it("create ticket with invalid attachments fd integration") do
      ticket_params = { email: @ticket_req, subject: Faker::Lorem.characters(number: 200), description: Faker::Lorem.characters(number: 300), fd_ticket_id: Random.rand(1..998), attachments: [Random.rand(999)] }
      @request.env["CONTENT_TYPE"] = "multipart/form-data"
      post(:create, construct_params(ticket_params))
      assert_response(400)
      expect(JSON.parse(response.body)['errors'][0]['message']).to(eq('It should be of type valid file format'))
    end

  end
end
