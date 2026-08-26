require_relative '../../spec_helper'
module Ticket
  RSpec.describe TicketSubscriptionsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::TicketSubscriptionsTestHelper)
    before do
      setup
      common_setup
    end
    def common_setup
      stub_private_api
    end
    def wrap_cname(params)
      { :ticket_subscription => params }
    end
    def ticket
      @ticket ||= Helpdesk::Ticket.where(:deleted => false, :spam => false).order("created_at asc").first
      @ticket
    end
    def ticket_subscription(ticket)
      (Helpdesk::Subscription.tkt_watchers.where(:ticket_id => ticket.id).first or create_ticket_subscription(@agent.id, ticket))
    end

    describe '#Ticket list enhancements' do
      describe '#unwatch multiple' do
        def tickets(count)
          tickets = []
          count.times do
            tickets << create_new_ticket
          end
          tickets
        end

        before_all do
          set_private_api
        end

        it 'unwatch multiple' do
          multi_tickets = tickets(50)
          ticket_display_ids = []
          multi_tickets.each do |tic|
            create_ticket_subscription(@agent.id, tic)
            ticket_display_ids << tic.display_id
          end
          Sidekiq::Testing.inline! do
            put :unwatch_multiple, params: construct_params(ids: ticket_display_ids)[:params]
          end
          assert_response 204
          multi_tickets.each do |tic|
            expect(tic.reload.subscriptions.all.size).to eq(0)
          end
        end

        it 'unwatch multiple with partial success' do
          ticket.subscriptions.destroy_all
          ticket.reload
          ticket.subscriptions.build(user_id: @agent.id).save!
          spam_ticket = create_new_ticket
          spam_ticket.update_column(:spam, true)
          deleted_ticket = create_new_ticket
          deleted_ticket.update_column(:deleted, true)
          Sidekiq::Testing.inline! do
            put :unwatch_multiple, params: construct_params(ids: [ticket.display_id, 1234, spam_ticket.display_id, deleted_ticket.display_id])[:params]
          end
          assert_response 207
          response_hash = parse_response(response.body)
          expect(response_hash['success']).to eq('partial')
          expect(response_hash['total_count']).to eq(4)
          expect(response_hash['success_count']).to eq(1)
          expect(response_hash['failed_count']).to eq(3)
          expect(response_hash['errors'][0]['ids']).to eq([1234, spam_ticket.display_id, deleted_ticket.display_id])
          expect(ticket.reload.subscriptions.all.size).to eq(0)
        end

        it 'unwatch multiple with global access' do
          scope = { tickets_scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }
          privilege = ['manage_tickets', 'edit_ticket_properties']
          user = add_agent_with_privilege_scope(privilege, scope)
          @request.env['HTTP_AUTHORIZATION'] = set_authorization(user.single_access_token)
          ticket.subscriptions.destroy_all
          ticket.reload
          ticket.subscriptions.build(user_id: user.id).save!
          ticket1 = create_new_ticket
          ticket1.subscriptions.destroy_all
          ticket1.reload
          ticket1.subscriptions.build(user_id: user.id).save!
          Sidekiq::Testing.inline! do
            put :unwatch_multiple, params: construct_params(ids: [ticket.display_id, ticket1.display_id])[:params]
          end
          assert_response 204
          expect(ticket.reload.subscriptions.all.size).to eq(0)
          expect(ticket1.reload.subscriptions.all.size).to eq(0)
        end

        it 'unwatch multiple with group access' do
          scope = { tickets_scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }
          privilege = ['manage_tickets', 'edit_ticket_properties']
          user = add_agent_with_privilege_scope(privilege, scope)
          @request.env['HTTP_AUTHORIZATION'] = set_authorization(user.single_access_token)
          ticket.subscriptions.destroy_all
          ticket.reload
          ticket.subscriptions.build(user_id: user.id).save!
          ticket1 = create_new_ticket
          ticket1.subscriptions.destroy_all
          ticket1.reload
          ticket1.subscriptions.build(user_id: user.id).save!
          Sidekiq::Testing.inline! do
            put :unwatch_multiple, params: construct_params(ids: [ticket.display_id, ticket1.display_id])[:params]
          end
          assert_response 207
          response_hash = parse_response(response.body)
          expect(response_hash['success']).to eq('partial')
          expect(response_hash['total_count']).to eq(2)
          expect(response_hash['success_count']).to eq(0)
          expect(response_hash['failed_count']).to eq(2)
          expect(ticket.reload.subscriptions.all.size).to eq(1)
          expect(ticket1.reload.subscriptions.all.size).to eq(1)
        end
      end
    end

    it("private index with invalid parent id") do
      get(:index, controller_params(:id => "X"))
      assert_response(400)
      match_json(invalid_ticket_id_response("id", "It should be of type Positive Integer", "datatype_mismatch"))
      get(:index, controller_params(:id => "0"))
      assert_response(400)
      match_json(invalid_ticket_id_response("id"))
      get(:index, controller_params(:id => 0))
      assert_response(400)
      match_json(invalid_ticket_id_response("id"))
    end
    it("private index") do
      ticket.subscriptions.destroy_all
      ticket.reload
      subscription = ticket_subscription(ticket)
      get(:index, controller_params(:id => ticket_display_id(subscription)))
      assert_response(200)
      resp = JSON.parse(@response.body)
      expect(1).to(eq(resp.size))
      expect(subscription.user_id).to(eq(resp["watcher_ids"].first))
    end
    it("private create with invalid params") do
      post(:create, construct_params(:id => "X"))
      assert_response(400)
      match_json(multi_error(["id", "It should be of type Positive Integer", "datatype_mismatch"], ["user_id", "This field cannot be empty", "missing_field"]))
      post(:create, construct_params({ :id => "0" }, {}))
      assert_response(400)
      match_json(multi_error(["id", "It should be of type Positive Integer", "invalid_value"], ["user_id", "This field cannot be empty", "missing_field"]))
      post(:create, construct_params({ :id => ticket.display_id }, {}))
      assert_response(400)
      match_json(invalid_ticket_id_response("user_id", "This field cannot be empty", "missing_field"))
      post(:create, construct_params({ :id => ticket.display_id }, :user_id => "X"))
      assert_response(400)
      match_json(invalid_ticket_id_response("user_id", "It should be of type Positive Integer", "datatype_mismatch"))
      post(:create, construct_params({ :id => ticket.display_id }, :user_id => 0))
      assert_response(400)
      match_json(invalid_ticket_id_response("user_id", "It should be of type Positive Integer", "invalid_value"))
    end
    it("private create") do
      ticket.subscriptions.destroy_all
      ticket.reload
      post(:create, construct_params({ :id => ticket.display_id }, :user_id => @agent.id))
      subscription = ticket.subscriptions.find_by(:user_id => @agent.id)
      assert_response(204)
    end
    it("private unwatch with invalid params") do
      put(:unwatch, construct_params({ :id => "X" }, {}))
      assert_response(400)
      match_json(multi_error(["id", "It should be of type Positive Integer", "datatype_mismatch"], ["user_id", "This field cannot be empty", "missing_field"]))
      put(:unwatch, construct_params({ :id => "0" }, {}))
      assert_response(400)
      match_json(multi_error(["id", "It should be of type Positive Integer", "invalid_value"], ["user_id", "This field cannot be empty", "missing_field"]))
      put(:unwatch, construct_params({ :id => ticket.display_id }, :user_id => "X"))
      assert_response(400)
      match_json(invalid_ticket_id_response("user_id", "It should be of type Positive Integer", "datatype_mismatch"))
      put(:unwatch, construct_params({ :id => ticket.display_id }, :user_id => 0))
      assert_response(400)
      match_json(invalid_ticket_id_response("user_id", "It should be of type Positive Integer", "invalid_value"))
    end
    it("private unwatch with invalid ticket id") do
      put(:unwatch, construct_params({ :id => 1234 }, :user_id => @agent.id))
      assert_response(400)
      match_json(invalid_ticket_id_response("ticket_id", "ticket_not_found", "invalid_value"))
      spam_ticket = create_new_ticket
      spam_ticket.update_column(:spam, true)
      put(:unwatch, construct_params({ :id => spam_ticket.display_id }, :user_id => @agent.id))
      match_json(invalid_ticket_id_response("ticket_id", "ticket_not_found", "invalid_value"))
      deleted_ticket = create_new_ticket
      deleted_ticket.update_column(:deleted, true)
      put(:unwatch, construct_params({ :id => deleted_ticket.display_id }, :user_id => @agent.id))
      match_json(invalid_ticket_id_response("ticket_id", "ticket_not_found", "invalid_value"))
    end
    it("private unwatch with invalid user id") do
      ticket = create_new_ticket
      put(:unwatch, construct_params({ id: ticket.display_id }, user_id: 1234567890))
      match_json(invalid_ticket_id_response("user_id", "User Not Found", "invalid_value"))
    end
    it("private create and unwatch") do
      ticket.subscriptions.destroy_all
      ticket.reload
      ticket.subscriptions.build(:user_id => @agent.id).save!
      put(:unwatch, construct_params({ :id => ticket.display_id }, :user_id => @agent.id))
      assert_response(204)
      expect("").to(eq(@response.body))
      ticket.reload
      expect(0).to(eq(ticket.subscriptions.all.size))
    end
    it("private unsubscribe with invalid params") do
      get(:unsubscribe, controller_params(:id => "X"))
      assert_response(400)
      match_json(invalid_ticket_id_response("id", "It should be of type Positive Integer", "datatype_mismatch"))
      get(:unsubscribe, controller_params(:id => "0"))
      assert_response(400)
      match_json(invalid_ticket_id_response("id", "It should be of type Positive Integer", "invalid_value"))
    end
    it("private create and unsubscribe") do
      ticket.subscriptions.destroy_all
      ticket.reload
      ticket.subscriptions.build(:user_id => @agent.id).save!
      get(:unsubscribe, controller_params(:id => ticket.display_id))
      assert_response(302)
      expect(@response.body.index("#{Rails.application.routes.url_helpers.helpdesk_ticket_path(ticket)}")).to(be_truthy)
      ticket.reload
      expect(0).to(eq(ticket.subscriptions.all.size))
    end
    it("private unwatch multiple with partial success") do
      ticket.subscriptions.destroy_all
      ticket.reload
      ticket.subscriptions.build(:user_id => @agent.id).save!
      spam_ticket = create_new_ticket
      spam_ticket.update_column(:spam, true)
      deleted_ticket = create_new_ticket
      deleted_ticket.update_column(:deleted, true)
      Sidekiq::Testing.inline! do
        put(:unwatch_multiple, construct_params(ids: ([ticket.display_id, 1234, spam_ticket.display_id, deleted_ticket.display_id])))
      end
      assert_response(207)
      response_hash = parse_response(response.body)
      expect(response_hash["success"]).to(eq("partial"))
      expect(response_hash["total_count"]).to(eq(4))
      expect(response_hash["success_count"]).to(eq(1))
      expect(response_hash["failed_count"]).to(eq(3))
      expect(response_hash["errors"][0]["ids"]).to(eq([1234, spam_ticket.display_id, deleted_ticket.display_id]))
      ticket.reload
      expect(0).to(eq(ticket.subscriptions.all.size))
    end
    it("private unwatch multiple") do
      ticket.subscriptions.destroy_all
      ticket.reload
      ticket.subscriptions.build(:user_id => @agent.id).save!
      ticket1 = create_new_ticket
      ticket1.subscriptions.destroy_all
      ticket1.reload
      ticket1.subscriptions.build(:user_id => @agent.id).save!
      Sidekiq::Testing.inline! do
        put(:unwatch_multiple, construct_params(ids: ([ticket.display_id, ticket1.display_id])))
      end
      assert_response(204)
      ticket.reload
      ticket1.reload
      expect(0).to(eq(ticket.subscriptions.all.size))
      expect(0).to(eq(ticket1.subscriptions.all.size))
    end
    it("private unwatch multiple with global access") do
      scope = { :tickets_scope => User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"] }
      privilege = ["manage_tickets", "edit_ticket_properties"]
      user = add_agent_with_privilege_scope(privilege, scope)
      @request.env["HTTP_AUTHORIZATION"] = set_authorization(user.single_access_token)
      ticket.subscriptions.destroy_all
      ticket.reload
      ticket.subscriptions.build(:user_id => user.id).save!
      ticket1 = create_new_ticket
      ticket1.subscriptions.destroy_all
      ticket1.reload
      ticket1.subscriptions.build(:user_id => user.id).save!
      Sidekiq::Testing.inline! do
        put(:unwatch_multiple, construct_params(ids: ([ticket.display_id, ticket1.display_id])))
      end
      assert_response(204)
      ticket.reload
      ticket1.reload
      expect(0).to(eq(ticket.subscriptions.all.size))
      expect(0).to(eq(ticket1.subscriptions.all.size))
    end
    it("private unwatch multiple with group access") do
      scope = { :tickets_scope => User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }
      privilege = ["manage_tickets", "edit_ticket_properties"]
      user = add_agent_with_privilege_scope(privilege, scope)
      @request.env["HTTP_AUTHORIZATION"] = set_authorization(user.single_access_token)
      ticket.subscriptions.destroy_all
      ticket.reload
      ticket.subscriptions.build(:user_id => user.id).save!
      ticket1 = create_new_ticket
      ticket1.subscriptions.destroy_all
      ticket1.reload
      ticket1.subscriptions.build(:user_id => user.id).save!
      put(:unwatch_multiple, construct_params(:ids => ([ticket.display_id, ticket1.display_id])))
      assert_response(207)
      response_hash = parse_response(response.body)
      expect(response_hash["success"]).to(eq("partial"))
      expect(response_hash["total_count"]).to(eq(2))
      expect(response_hash["success_count"]).to(eq(0))
      expect(response_hash["failed_count"]).to(eq(2))
      ticket.reload
      ticket1.reload
      expect(1).to(eq(ticket.subscriptions.all.size))
      expect(1).to(eq(ticket1.subscriptions.all.size))
    end
    private
    def ticket_display_id(subscription)
      ticket_obj = @account.tickets.find_by(:id => subscription.ticket_id)
      ticket_obj.display_id
    end
    def set_authorization(access_token)
      ActionController::HttpAuthentication::Basic.encode_credentials(access_token, "X")
    end
  end
end
