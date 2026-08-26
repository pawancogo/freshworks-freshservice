# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe Change::TicketsController, type: :controller, v2_controller: true do
  routes { Change::Engine.routes }

  include GroupHelper
  include RolesHelper
  include Itil::ChangeHelper
  include TicketHelper
  include Cmdb::CmdbTestHelper
  include Itil::ItilModuleHelper
  include WorkspacesHelper
  include WorkspaceHelper
  include Itil::ModulesAssociationHelper

  before(:each) do
    setup
  end

  def wrap_cname(params)
    { ticket: params }
  end

  let(:change) { create_change }

  let(:ticket) { create_ticket }

  let(:user) { add_test_agent(@account) }

  before(:each) do
    stub_private_api
  end

  def meta_data(has_next: false)
    { meta: { has_next: has_next } }
  end

  describe '#list' do
    context 'privilege' do
      it 'should not list associated tickets if user not having view and edit change access - index' do
        custom_role_without_change = create_role({ name: 'restricted change view and edit role', privilege_list: user.abilities - [:view_changes, :edit_changes] } )
        restricted_user = add_agent(@account, { role_ids: ["#{custom_role_without_change.id}"], privileges: custom_role_without_change.privileges })
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes' })
        expect(response).to have_http_status(403)
      end
    end

    context 'ticket' do
      it 'should list tickets and verify ticket pattern' do
        items = []
        30.times do
          items << create_ticket
        end
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes', filter: Itil::ApiItilConstants::LIST })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['tickets'].length).to be_eql(30)
        expect(result).to match_json_expression(Ticket::TicketBlueprint.render_as_json(items, { view: :api_association, root: :tickets }).merge(meta_data(has_next: result['meta']['has_next'])))
      end

      it 'should should load associated tickets and verify ticket pattern' do
        items = []
        requesters = []
        30.times do
          ticket = create_ticket
          items << ticket
          requesters << ticket.requester
          map_itil_records(change, ticket.id, Itil::ApiItilConstants::TICKET_TYPE.to_sym, :link)
        end
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['tickets'].length).to be_eql(30)
        expect(result).to match_json_expression(Ticket::TicketBlueprint.render_as_json(items, { view: :associated_tickets, root: :tickets }).merge(UserBlueprint.render_as_json(requesters, { view: :summary, root: :requesters })).merge(meta_data))
      end

      it 'should return 200 response with associated ticket - archived index' do
        ticket = create_ticket(status: 5, requester_id: @agent.id)
        map_itil_records(change, ticket.id, Itil::ApiItilConstants::TICKET_TYPE.to_sym, :link)
        allow(Config).to receive(:archival).and_return(Config.new({ config: { archive_ticket_after: 0 } }))
        allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:archive_ticket?).and_return(true))
        Archive::TicketWorker.new.perform(ticket_id: ticket.id)
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes', filter: Itil::ApiItilConstants::ARCHIVED })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['tickets'][0]['archived']).to be_eql(true)
      end

      it 'should fail when archival feature is not present' do
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes', filter: Itil::ApiItilConstants::ARCHIVED })
        expect(response).to have_http_status(403)
        expect(JSON.parse(response.body)['message']).to be_eql('The ticket_archival feature(s) is/are not supported in your plan. Please upgrade your account to use it.')
      end

      it 'should fail when if invalid params sent ' do
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes', invalid_page: 2, filter: Itil::ApiItilConstants::LIST })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('invalid_page', :invalid_field,  message: 'Unexpected/invalid field in request')])
      end

      it 'should fail when if invalid filter params sent ' do
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes', filter: 'invalid' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('filter', :"It should be one of these values: 'archived,list,archived_tickets_caused,associated_tickets_caused'", code: :invalid_value)])
      end

      it 'should fail when if invalid filter per page sent ' do
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes', filter: Itil::ApiItilConstants::LIST, per_page: Itil::ApiItilConstants::MAX_ASSOCIATIONS_LIMIT + 1 })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('per_page', :"It should be a Positive Integer less than or equal to #{Itil::ApiItilConstants::MAX_ASSOCIATIONS_LIMIT}", code: :invalid_value)])
      end
    end

    context 'ticket_cause' do
      it 'should list tickets and verify ticket pattern' do
        items = []
        30.times do
          items << create_ticket
        end
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes', filter: Itil::ApiItilConstants::LIST, module_type: Itil::ApiItilConstants::LINK_TYPE_CHANGE_CAUSE })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['tickets'].length).to be_eql(30)
        expect(result).to match_json_expression(Ticket::TicketBlueprint.render_as_json(items, { view: :api_association, root: :tickets }).merge(meta_data(has_next: result['meta']['has_next'])))
      end

      it 'should should load associated tickets caused and verify ticket pattern' do
        items = []
        requesters = []
        30.times do
          ticket = create_ticket
          items << ticket
          requesters << ticket.requester
          map_itil_records(change, ticket.id, Itil::ApiItilConstants::TICKET_CAUSE_TYPE.to_sym, :link)
        end
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes', filter: Itil::ApiItilConstants::ASSOCIATED_TICKETS_CAUSED })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['tickets'].length).to be_eql(30)
        expect(result).to match_json_expression(Ticket::TicketBlueprint.render_as_json(items, { view: :associated_tickets, root: :tickets }).merge(UserBlueprint.render_as_json(requesters, { view: :summary, root: :requesters })).merge(meta_data))
      end

      it 'should return 200 response with associated ticket cause - archived index' do
        ticket = create_ticket(status: 5, requester_id: @agent.id)
        map_itil_records(change, ticket.id, Itil::ApiItilConstants::TICKET_CAUSE_TYPE.to_sym, :link)
        allow(Config).to receive(:archival).and_return(Config.new({ config: { archive_ticket_after: 0 } }))
        allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:archive_ticket?).and_return(true))
        Archive::TicketWorker.new.perform(ticket_id: ticket.id)
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes', filter: Itil::ApiItilConstants::ARCHIVED_TICKETS_CAUSED })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['tickets'][0]['archived']).to be_eql(true)
      end

      it 'should list tickets and verify meta' do
        @account.tickets.destroy_all
        60.times do
          create_ticket
        end
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes', page: 2, filter: Itil::ApiItilConstants::LIST, module_type: Itil::ApiItilConstants::LINK_TYPE_CHANGE_CAUSE })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['tickets'].length).to be_eql(30)
      end

      it 'should fail when if invalid module type sent ' do
        get :index, controller_params({ change_id: change.display_id, type: 'itil_changes', filter: Itil::ApiItilConstants::LIST, module_type: 'invalid_module_type' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('module_type', :"It should be one of these values: 'change,change_cause'", code: :invalid_value)])
      end
    end
  end

  describe '#privilege' do
    before(:each) do
      custom_role_without_change = create_role({ name: 'restricted change create role', privilege_list: user.abilities - [:edit_changes] } )
      restricted_user = add_agent(@account, { role_ids: ["#{custom_role_without_change.id}"], privileges: custom_role_without_change.privileges })
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
    end

    it 'should not search tickets when user not having edit change access' do
      get :api_search, controller_params({})
      expect(response).to have_http_status(403)
    end

    it 'should not associate tickets when user not having edit change access' do
      put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' })
      expect(response).to have_http_status(403)
    end

    it 'should not associate tickets when user not having edit change access' do
      delete :destroy, construct_params({ change_id: change.display_id, type: 'itil_changes', id: ticket.id })
      expect(response).to have_http_status(403)
    end
  end

  describe '#associate' do
    context 'valid' do
      [Itil::ApiItilConstants::TICKET_TYPE, Itil::ApiItilConstants::TICKET_CAUSE_TYPE].each do |association_type|
        it "should associate multiple tickets and verify ticket associations pattern - #{association_type}" do
          ticket_two = create_ticket
          put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { item_ids: [ticket.display_id, ticket_two.display_id], module_type: association_type })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)).to match_json_expression(Ticket::TicketBlueprint.render_as_json([ticket, ticket_two], { view: :associated_tickets, root: :tickets }).merge(UserBlueprint.render_as_json([ticket.requester, ticket_two.requester], { view: :summary, root: :requesters })))
        end
      end

      it 'should associate the tickets when one of them is already associated and the other is not associated yet' do
        ticket_two = create_ticket
        change = create_change
        map_itil_records(change, ticket.id, Itil::ApiItilConstants::TICKET_TYPE.to_sym, :link)
        put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { item_ids: [ticket.display_id, ticket_two.display_id], module_type: Itil::ApiItilConstants::TICKET_TYPE })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to match_json_expression(Ticket::TicketBlueprint.render_as_json([ticket_two], { view: :associated_tickets, root: :tickets }).merge(UserBlueprint.render_as_json([ticket_two.requester], { view: :summary, root: :requesters })))
      end

      context 'with itil multi association feature' do

        [Itil::ApiItilConstants::TICKET_TYPE, Itil::ApiItilConstants::TICKET_CAUSE_TYPE].each do |association_type|
          it "should associate multiple tickets and verify ticket associations pattern - #{association_type}" do
            ticket_two = create_ticket
            put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { item_ids: [ticket.display_id, ticket_two.display_id], module_type: association_type })
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            expect(JSON.parse(response.body)).to match_json_expression(Ticket::TicketBlueprint.render_as_json([ticket, ticket_two], { view: :associated_tickets, root: :tickets }).merge(UserBlueprint.render_as_json([ticket.requester, ticket_two.requester], { view: :summary, root: :requesters })))
          end
        end
      end

      describe '#save_onboarding_progress' do
        before(:each) do
          Config.destroy_nuo_progress!
          Config.clear_cache_for(:nuo_progress)
        end

        context 'when can_save_progress? returns false' do
          it 'should not save onboarding guide progress' do
            allow(controller).to receive(:can_save_progress?).and_return(false)
            new_ticket = create_ticket
            put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { item_ids: [ticket.display_id, new_ticket.display_id], module_type: Itil::ApiItilConstants::TICKET_TYPE })
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            expect(Config.nuo_progress).to be_nil
          end
        end

        context 'when can_save_progress? returns true' do
          it 'should save onboarding guide progress' do
            allow(controller).to receive(:can_save_progress?).and_return(true)
            new_ticket = create_ticket
            put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { item_ids: [ticket.display_id, new_ticket.display_id], module_type: Itil::ApiItilConstants::TICKET_TYPE })
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            expect(Config.nuo_progress[:config]['recommended_features']['change_management']).to include({'associate_change' => true})
          end
        end
      end
    end

    context 'invalid' do
      it 'should throw error when invalid change sent' do
        put :associate, construct_params({ change_id: Time.now.to_i, type: 'itil_changes' })
        expect(response).to have_http_status(404)
      end

      it 'should throw error when all the tickets which are passed are already associated' do
        ticket_two = create_ticket
        change = create_change
        map_itil_records(change, ticket_two.id, :ticket, :link)
        map_itil_records(change, ticket.id, :ticket, :link)
        put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { item_ids: [ticket.display_id, ticket_two.display_id], module_type: Itil::ApiItilConstants::TICKET_TYPE })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: 'Selected ticket(s) are already associated with this change', code: :invalid_value)])
      end

      it 'should throw error when required params not sent' do
        put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('item_ids', :"This field cannot be empty", code: :missing_field),
          bad_request_error_pattern('module_type', :"This field cannot be empty", code: :missing_field)])
      end

      it 'should throw error when required params sent as string' do
        put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { item_ids: 'invalid_string', module_type: Itil::ApiItilConstants::TICKET_TYPE })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: 'The value provided is of type String.It should be of type Array', code: :datatype_mismatch)])
      end

      it 'should throw error when required params sent as integer' do
        put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { item_ids: Time.now.to_i, module_type: Itil::ApiItilConstants::TICKET_TYPE })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: 'The value provided is of type Integer.It should be of type Array', code: :datatype_mismatch)])
      end

      it 'should throw error when required params as invalid and valid tickets are sent' do
        invalid_ticket = Time.now.to_i
        put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { item_ids: [invalid_ticket, ticket.display_id], module_type: Itil::ApiItilConstants::TICKET_TYPE })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('item_ids', nil, append_msg: "Either you do not have access to following tickets or they do not exist: #{invalid_ticket}", code: :invalid_value)])
      end

      it 'should throw error when invalid module type sent' do
        put :associate, construct_params({ change_id: change.display_id, type: 'itil_changes' }, { item_ids: [ticket.display_id], module_type: 'invalid_module_type' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('module_type', nil, append_msg: "It should be one of these values: 'ticket,ticket_cause'", code: :invalid_value)])
      end
    end
  end

  describe '#detach' do
    it 'should detach ticket from a change' do
      map_itil_records(change, ticket.id, :ticket, :link)
      delete :destroy, construct_params({ change_id: change.display_id, type: 'itil_changes', id: ticket.display_id, module_type: Itil::ApiItilConstants::TICKET_TYPE })
      expect(response).to have_http_status(204)
    end

    it 'should detach ticket_cause from a change' do
      map_itil_records(change, ticket.id, Itil::ApiItilConstants::TICKET_CAUSE_TYPE.to_sym, :link)
      delete :destroy, construct_params({ change_id: change.display_id, type: 'itil_changes', id: ticket.display_id, module_type: Itil::ApiItilConstants::TICKET_CAUSE_TYPE })
      expect(response).to have_http_status(204)
    end

    context '#invalid' do
      it 'should throw error when invalid changes sent' do
        delete :destroy, construct_params({ change_id: Time.now.to_i, type: 'itil_changes', id: ticket.display_id, module_type: Itil::ApiItilConstants::TICKET_TYPE })
        expect(response).to have_http_status(404)
      end

      it 'should throw error when associated ticket not sent to detach' do
        delete :destroy, construct_params({ change_id: change.display_id, type: 'itil_changes', id: ticket.display_id, module_type: Itil::ApiItilConstants::TICKET_TYPE })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ticket_display_id', nil, append_msg: 'This ticket is not associated with this change.', code: :invalid_value)])
      end

      it 'should throw error when invalid ticket sent for detach' do
        delete :destroy, construct_params({ change_id: change.display_id, type: 'itil_changes', id: Time.now.to_i, module_type: Itil::ApiItilConstants::TICKET_TYPE })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('ticket_display_id', nil, append_msg: 'Either you do not have access to following ticket or they do not exist.', code: :invalid_value)])
      end

      it 'should throw error when invalid module type sent for detach' do
        delete :destroy, construct_params({ change_id: change.display_id, type: 'itil_changes', id: Time.now.to_i, module_type: 'invalid_module_type' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('module_type', nil, append_msg: "It should be one of these values: 'ticket,ticket_cause'", code: :invalid_value)])
      end
    end
  end

  describe '#api_search' do
    it 'should verify ticket association pattern' do
      subject = Faker::Lorem.words(number: 10).join(' ')
      ticket = create_ticket(status: 5, subject: subject)
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([ticket])
      get :api_search, controller_params({ q: subject.first(10) })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)).to match_json_expression(Ticket::TicketBlueprint.render_as_json([ticket], { view: :api_association, root: :tickets }))
    end

    it 'should throw error when invalid params sent' do
      subject = Faker::Lorem.words(number: 10).join(' ')
      get :api_search, controller_params({ query: subject.first(10) })
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('query', :'Unexpected/invalid field in request', code: :invalid_field)])
    end
  end
end
