# frozen_string_literal: true
require_relative '../../spec_helper'

module Csat
  RSpec.describe SurveyContactsController, type: :controller, v2_controller: true do
    routes { Csat::Engine.routes }
    include SurveyServHelper
    include TicketHelper
    include GroupHelper

    let(:ticket) { create_ticket }

    def wrap_cname(params)
      { survey_contact: params }
    end

    before(:each) do
      setup
      stub_private_api
      allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
      @agent.make_current
    end

    describe '# show' do
      it 'should not return contacts when authorization is invalid' do
        get :show, controller_params({ id: @agent.id })
        expect(response).to have_http_status(401)
      end

      it 'should not return contacts when authorization is not present' do
        @request.headers['Authorization'] = nil
        get :show, controller_params({ id: @agent.id })
        expect(response).to have_http_status(401)
      end

      it 'should return contacts' do
        payload = payload_with_user_privileges.merge({ user_id: @agent.id })
        @request.headers['Authorization'] = jwt_token(payload: payload)
        get :show, controller_params({ id: @agent.id })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = parsed_response
        expect(result['id']).to be_eql(@agent.id)
        expect(result['name']).to be_eql(@agent.deactivated_name)
      end

      it 'should return contacts if organisation is present in the accounts' do
        @account.make_current
        allow_any_instance_of(Organisation).to receive(:account_ids).and_return([@account.id])
        freshid_account_id = Faker::Number.number(digits: 18)
        organisation = Organisation.create(name: Faker::Lorem.word, msp_org: true, org_uid: Faker::Number.number(digits: 18))
        OrgAccount.create(account_id: @account.id, org_id: organisation.id, freshid_account_id: freshid_account_id)
        @account.organisation_from_cache
        @request.headers['Authorization'] = jwt_token
        get :show, controller_params({ id: @agent.id })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = parsed_response
        expect(result['id']).to be_eql(@agent.id)
        expect(result['name']).to be_eql(@agent.name)
      ensure
        organisation.destroy
        Account.reset_current
        organisation.clear_cache_by_account_id
        @account.clear_organisation_from_cache
      end
    end

    describe '# api_search' do
      it 'should not return contacts when invalid param is sent' do
        @request.headers['Authorization'] = jwt_token
        get :api_search, controller_params({ id: 'test' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('id', :'Unexpected/invalid field in request', code: :invalid_field)])
      end

      it 'should not return contacts when authorization is not present' do
        @request.headers['Authorization'] = nil
        get :api_search, controller_params({ q: 'test' })
        expect(response).to have_http_status(401)
      end

      it 'should not return contacts when query params is not present' do
        @request.headers['Authorization'] = jwt_token
        get :api_search, controller_params({})
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('errors', :'Missing query params', code: :invalid_value)])
      end

      it 'should return contacts' do
        @request.headers['Authorization'] = jwt_token
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([@agent])
        get :api_search, controller_params({ q: 'test' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = parsed_response[0]
        expect(result['id']).to be_eql(@agent.id)
        expect(result['name']).to be_eql(@agent.name)
      end

      it 'should return contacts if query params is blank' do
        @request.headers['Authorization'] = jwt_token
        get :api_search, controller_params({ q: '' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should return contacts if search service failure' do
        @request.headers['Authorization'] = jwt_token
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_raise(StandardError.new('search v2 exception'))
        get :api_search, controller_params({ q: @agent.name })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = parsed_response[0]
        expect(result['id']).to be_eql(@agent.id)
        expect(result['name']).to be_eql(@agent.name)
      end
    end

    describe '# identify_contact' do
      it 'should not return contacts info when authorization is invalid' do
        post :identify_contact, construct_params({})
        expect(response).to have_http_status(401)
      end

      it 'should not return contacts info when authorization product_tenant is not sent' do
        @request.headers['Authorization'] = jwt_token(payload: { organisation_id: current_account.organisation&.id })
        post :identify_contact, construct_params({})
        expect(response).to have_http_status(401)
      end

      it 'should not return contacts info when invalid ticket is sent' do
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges)
        post :identify_contact, construct_params({ id: @agent.id, transaction_id: Time.now.to_i })
        expect(response).to have_http_status(404)
      end

      it 'should not return contacts info when invalid contacts is sent' do
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges)
        post :identify_contact, construct_params({ id: Time.now.to_i, transaction_id: ticket.display_id })
        expect(response).to have_http_status(404)
      end

      it 'should not return contacts info when invalid params is sent' do
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges)
        post :identify_contact, construct_params({ id: @agent.id, transaction_id: Time.now.to_i, invalid_param: Time.now.to_i })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should return contacts info and verify with placeholders' do
        placeholder_tags = ['{{ticket.id}}', '{{ticket.subject}}']
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges(payload_data: { placeholder_tags: placeholder_tags }))
        transaction_id = "#{SecureRandom.uuid}__#{ticket.display_id}"
        post :identify_contact, construct_params({ id: @agent.id, transaction_id: transaction_id })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        match_json(SurveyContactBlueprint.render_as_json(@agent, view: :channel_contact, ticket: ticket, transaction_id: transaction_id, placeholders: placeholder_tags))
      end

      it 'should return contacts info and verify with placeholders' do
        placeholder_tags = ['{{service_desk_name}}']
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges(payload_data: { placeholder_tags: placeholder_tags }))
        post :identify_contact, construct_params({ id: @agent.id })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        match_json(SurveyContactBlueprint.render_as_json(@agent, view: :channel_contact, placeholders: placeholder_tags))
      end

      it 'should return contacts info and verify with placeholders' do
        placeholder_tags = ['{{service_desk_name}}']
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges(payload_data: { placeholder_tags: placeholder_tags }))
        post :identify_contact, construct_params({ contact_id: @agent.id })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        match_json(SurveyContactBlueprint.render_as_json(@agent, view: :channel_contact, placeholders: placeholder_tags))
      end

      it 'should return contacts info and verify without placeholders' do
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges)
        transaction_id = "#{SecureRandom.uuid}__#{ticket.display_id}"
        post :identify_contact, construct_params({ id: @agent.id, transaction_id: transaction_id })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        match_json(SurveyContactBlueprint.render_as_json(@agent, view: :channel_contact, ticket: ticket, transaction_id: transaction_id))
      end
    end

    describe '# count' do
      it 'should verify count for users' do
        scheduled_trigger = FactoryBot.create(:csat_scheduled_trigger, audience: 'users', config: {'condition_data': {}})
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges(payload_data: { audience: { 'audience_id': scheduled_trigger.id } }))
        get :count, controller_params({})
        expect(parsed_response['count']).to be_eql(@account.users.count)
      end

      it 'should verify count for agents' do
        scheduled_trigger = FactoryBot.create(:csat_scheduled_trigger, audience: 'agents', config: {'condition_data': {}})
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges(payload_data: { audience: { 'audience_id': scheduled_trigger.id } }))
        get :count, controller_params({})
        expect(parsed_response['count']).to be_eql(@account.technicians.count)
      end

      it 'should verify count for requesters' do
        scheduled_trigger = FactoryBot.create(:csat_scheduled_trigger, audience: 'requesters', config: {'condition_data': {}})
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges(payload_data: { audience: { 'audience_id': scheduled_trigger.id } }))
        get :count, controller_params({})
        expect(parsed_response['count']).to be_eql(@account.contacts.count)
      end

      it 'should not return count when invalid survey_trigger sent' do
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges(payload_data: { audience: { 'audience_id': Time.now.to_i } }))
        get :count, controller_params({})
        expect(response).to have_http_status(404)
      end
    end

    describe '# index' do
      it 'should verify contacts data for agents with meta' do
        61.times do
          add_test_agent(@account)
        end
        scheduled_trigger = FactoryBot.create(:csat_scheduled_trigger, audience: 'agents', config: {'condition_data': {}})
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges(payload_data: { audience: { 'audience_id': scheduled_trigger.id } }))
        get :index, controller_params({ page: 2, per_page: 30 })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['contacts'].map { |h| h.transform_keys(&:to_sym) }).to eq(SurveyContactBlueprint.render_as_hash(@account.technicians.offset(30).limit(30), view: :basic))
        expect(parsed_response['_links']['next']['href']).to be_eql("#{@account.url_protocol}://#{@account.full_domain}/api/_/csat/contacts?page=3&per_page=30")
        expect(parsed_response['_links']['prev']['href']).to be_eql("#{@account.url_protocol}://#{@account.full_domain}/api/_/csat/contacts?page=1&per_page=30")
        expect(parsed_response['_links']['count']['href']).to be_eql("#{@account.url_protocol}://#{@account.full_domain}/api/_/csat/contacts-count")
      end

      it 'should verify contacts data for agents with group_id filter and meta' do
        group = create_group(@account)
        group_agents = []
        61.times do
          agent = add_test_agent(@account)
          agent.group_ids = [group.id]
          agent.save
          group_agents << agent
        end
        scheduled_trigger = FactoryBot.create(:csat_scheduled_trigger, audience: 'agents', config: {'condition_data': {
          'any' => [
            { 'name' => 'group_ids', 'operator' => 'includes', 'value' => [group.id] }
          ]
        }})
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges(payload_data: { audience: { 'audience_id': scheduled_trigger.id } }))
        get :index, controller_params({ page: 2, per_page: 30 })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['contacts'].length).to eq(30)
        expect(parsed_response['_links']['next']['href']).to be_eql("#{@account.url_protocol}://#{@account.full_domain}/api/_/csat/contacts?page=3&per_page=30")
        expect(parsed_response['_links']['prev']['href']).to be_eql("#{@account.url_protocol}://#{@account.full_domain}/api/_/csat/contacts?page=1&per_page=30")
        expect(parsed_response['_links']['count']['href']).to be_eql("#{@account.url_protocol}://#{@account.full_domain}/api/_/csat/contacts-count")
      end

      it 'should verify contacts data for agents with group_id and vip_user filter and meta' do
        group = create_group(@account)
        group_vip_agents = []
        61.times do
          agent = add_test_agent(@account)
          agent.group_ids = [group.id]
          agent.vip_user = true
          agent.save
          group_vip_agents << agent
        end
        scheduled_trigger = FactoryBot.create(:csat_scheduled_trigger, audience: 'agents', config: {'condition_data': {
          'all' => [
            { 'name' => 'group_ids', 'operator' => 'includes', 'value' => [group.id] },
            { 'name' => 'vip_user', 'operator' => 'is', 'value' => 'selected' }
          ]
        }})
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges(payload_data: { audience: { 'audience_id': scheduled_trigger.id } }))
        get :index, controller_params({ page: 2, per_page: 30 })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['contacts'].length).to eq(30)
        expect(parsed_response['_links']['next']['href']).to be_eql("#{@account.url_protocol}://#{@account.full_domain}/api/_/csat/contacts?page=3&per_page=30")
        expect(parsed_response['_links']['prev']['href']).to be_eql("#{@account.url_protocol}://#{@account.full_domain}/api/_/csat/contacts?page=1&per_page=30")
        expect(parsed_response['_links']['count']['href']).to be_eql("#{@account.url_protocol}://#{@account.full_domain}/api/_/csat/contacts-count")
      end

      it 'should verify contacts data for agents with group_id or vip_user filter using any condition and meta' do
        group = create_group(@account)
        group_vip_agents = []
        61.times do
          agent = add_test_agent(@account)
          agent.group_ids = [group.id]
          agent.vip_user = true
          agent.save
          group_vip_agents << agent
        end
        scheduled_trigger = FactoryBot.create(:csat_scheduled_trigger, audience: 'agents', config: {'condition_data': {
          'any' => [
            { 'name' => 'group_ids', 'operator' => 'includes', 'value' => [group.id] },
            { 'name' => 'vip_user', 'operator' => 'is', 'value' => 'selected' }
          ]
        }})
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges(payload_data: { audience: { 'audience_id': scheduled_trigger.id } }))
        get :index, controller_params({page: 2, per_page: 30})
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['contacts'].length).to eq(30)
        expect(parsed_response['_links']['next']['href']).to be_eql("#{@account.url_protocol}://#{@account.full_domain}/api/_/csat/contacts?page=3&per_page=30")
        expect(parsed_response['_links']['prev']['href']).to be_eql("#{@account.url_protocol}://#{@account.full_domain}/api/_/csat/contacts?page=1&per_page=30")
        expect(parsed_response['_links']['count']['href']).to be_eql("#{@account.url_protocol}://#{@account.full_domain}/api/_/csat/contacts-count")
      end

      it 'should verify contacts data with agents name' do
        new_agent = add_test_agent(@account)
        name = Faker::Lorem.words(number: 2).join(' ')
        new_agent.first_name = name
        new_agent.save
        scheduled_trigger = FactoryBot.create(:csat_scheduled_trigger, audience: 'agents', config: {'condition_data': {
          'all' => [
            { 'name' => 'first_name', 'operator' => 'is', 'value' => name }
          ]
        }})
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges(payload_data: { audience: { 'audience_id': scheduled_trigger.id } }))
        get :index, controller_params({})
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['contacts'][0]['id']).to be_eql(new_agent.id)
      end

      it 'should not return contact when invalid survey_trigger sent' do
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges(payload_data: { audience: { 'audience_id': Time.now.to_i } }))
        get :index, controller_params({})
        expect(response).to have_http_status(404)
      end

      it 'should not return contact when max page limit is sent' do
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges(payload_data: { audience: { 'audience_id': Time.now.to_i } }))
        get :index, controller_params({per_page: ApiConstants::MAX_BULK_ITEMS + 1})
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('per_page', :"It should be a Positive Integer less than or equal to #{ApiConstants::MAX_BULK_ITEMS}", code: :invalid_value)])
      end
    end

    describe '# bulk_contacts' do
      it 'should not return contacts, when authorization is not sent' do
        post :bulk_contacts, construct_params({})
        expect(response).to have_http_status(401)
      end

      it 'should not return contacts when invalid contact params sent as hash' do
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges)
        post :bulk_contacts, construct_params({ contacts: {}})
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('contacts', :'The value provided is of type key/value pair.It should be of type Array', code: :datatype_mismatch)])
      end

      it 'should not return contacts when invalid contact params sent' do
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges)
        post :bulk_contacts, construct_params({ contacts: [ { invalid_param: 'test' } ] })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('invalid_param', :'Unexpected/invalid field in request', code: :invalid_field)])
      end

      it 'should not return contacts when invalid contact ids sent' do
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges)
        post :bulk_contacts, construct_params({ contacts: [ { id: @agent.id } ] })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'contacts', 'message' => 'It should be of type String', 'code' => 'datatype_mismatch', 'nested_field' => 'contacts.[0].id'}]})
      end

      it 'should not return contacts when max contact limit is sent' do
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges)
        contacts = []
        101.times { contacts << { id: "#{Time.now.to_i}" } }
        post :bulk_contacts, construct_params({ contacts: contacts })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [{'field' => 'contacts', 'message' => 'Total contacts params size is 101, it should not exceed 100', 'code' => 'invalid_value'}]})
      end

      it 'should return contacts when max contact limit is sent' do
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges)
        contacts = []
        100.times { contacts << { id: "#{Time.now.to_i}" } }
        post :bulk_contacts, construct_params({ contacts: contacts })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should return contacts for transactional' do
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges)
        transaction_id = "#{SecureRandom.uuid}__#{ticket.display_id}"
        post :bulk_contacts, construct_params({ contacts: [ { id: "#{@agent.id}", transaction_id: transaction_id } ], _links: nil })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        match_json(SurveyContactBlueprint.render_as_json([@agent], root: :contact_infos, view: :channel_contact, scheduled: false, ticket: ticket, transaction_id: transaction_id))
      end

      it 'should return bulk contacts(agent1, agent1 and agent2) for transactional flow' do
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges)
        new_ticket = create_ticket
        new_agent = add_test_agent(@account)
        post :bulk_contacts, construct_params({ contacts: [{ id: "#{@agent.id}", transaction_id: "#{SecureRandom.uuid}__#{ticket.display_id}" }, { id: "#{Time.now.to_i}", transaction_id: "#{SecureRandom.uuid}__#{ticket.display_id}" }, { id: "#{@agent.id}", transaction_id: "#{SecureRandom.uuid}__#{new_ticket.display_id}" }, { id: "#{new_agent.id}", transaction_id: "#{SecureRandom.uuid}__#{ticket.display_id}" }], _links: nil })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['contact_infos'].length).to be(3)
      end

      it 'should return contacts for transactional if contact_id sent' do
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges)
        transaction_id = "#{SecureRandom.uuid}__#{ticket.display_id}"
        post :bulk_contacts, construct_params({ contacts: [ { contact_id: "#{@agent.id}", transaction_id: transaction_id } ], _links: nil })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        match_json(SurveyContactBlueprint.render_as_json([@agent], root: :contact_infos, view: :channel_contact, scheduled: false, ticket: ticket, transaction_id: transaction_id))
      end

      it 'should return contacts if transaction id is null' do
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges)
        post :bulk_contacts, construct_params({ contacts: [ { id: "#{@agent.id}", transaction_id: nil } ], _links: nil })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        match_json(SurveyContactBlueprint.render_as_json([@agent], root: :contact_infos, view: :channel_contact, scheduled: true))
      end

      it 'should return contacts' do
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges)
        post :bulk_contacts, construct_params({ contacts: [ { id: "#{@agent.id}" } ], _links: nil })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        match_json(SurveyContactBlueprint.render_as_json([@agent], root: :contact_infos, view: :channel_contact, scheduled: true))
      end

      it 'should return contacts with user and account placeholders' do
        placeholder_tags = ['{{contact.first_name}}', '{{service_desk_name}}']
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges(payload_data: { placeholder_tags: placeholder_tags }))
        post :bulk_contacts, construct_params({ contacts: [ { id: "#{@agent.id}", transaction_id: nil } ] })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        match_json(SurveyContactBlueprint.render_as_json([@agent], root: :contact_infos, view: :channel_contact, scheduled: true, placeholders: placeholder_tags))
      end

      it 'should return bulk contacts with user and account placeholders' do
        placeholder_tags = ['{{contact.first_name}}', '{{service_desk_name}}']
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges(payload_data: { placeholder_tags: placeholder_tags }))
        new_agent = add_test_agent(@account)
        post :bulk_contacts, construct_params({ contacts: [ { id: "#{@agent.id}", transaction_id: nil },  { id: "#{new_agent.id}", transaction_id: nil } ] })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['contact_infos'].length).to be(2)
      end

      it 'should return contacts with user and account placeholders with departments, vip_user, department_head and change_department_head present' do
        agent = add_test_agent(account, department_users_attributes: { department_id: @account.departments.first.id })
        allow_any_instance_of(User).to receive(:vip_user).and_return(true)
        allow_any_instance_of(User).to receive(:department_head).and_return(true)
        allow_any_instance_of(User).to receive(:change_department_head).and_return(true)
        allow_any_instance_of(User).to receive(:language).and_return(nil)
        placeholder_tags = ['{{contact.first_name}}', '{{service_desk_name}}', '{{vip_user}}', '{{department_head}}', '{{change_department_head}}', '{{department_names}}', '{{language}}']
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges(payload_data: { placeholder_tags: placeholder_tags }))
        post :bulk_contacts, construct_params({ contacts: [ { id: "#{agent.id}" } ] })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        match_json(SurveyContactBlueprint.render_as_json([agent], root: :contact_infos, view: :channel_contact, scheduled: true, placeholders: placeholder_tags))
      end

      it 'should return contacts with ticket and account placeholders' do
        placeholder_tags = ['{{ticket.requester.first_name}}', '{{service_desk_name}}']
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges(payload_data: { placeholder_tags: placeholder_tags }))
        transaction_id = "#{SecureRandom.uuid}__#{ticket.display_id}"
        post :bulk_contacts, construct_params({ contacts: [ { id: "#{@agent.id}", transaction_id: transaction_id } ] })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        match_json(SurveyContactBlueprint.render_as_json([@agent], root: :contact_infos, view: :channel_contact, scheduled: false, placeholders: placeholder_tags, ticket: ticket, transaction_id: transaction_id))
      end

      it 'should return bulk contacts(agent1, agent1 and agent2) with ticket and account placeholders' do
        placeholder_tags = ['{{ticket.requester.first_name}}', '{{service_desk_name}}']
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges(payload_data: { placeholder_tags: placeholder_tags }))
        transaction_id = "#{SecureRandom.uuid}__#{ticket.display_id}"
        new_ticket = create_ticket
        new_agent = add_test_agent(@account)
        post :bulk_contacts, construct_params({ contacts: [ { id: "#{@agent.id}", transaction_id: transaction_id }, { id: "#{@agent.id}", transaction_id: "#{SecureRandom.uuid}__#{new_ticket.display_id}" }, { id: "#{new_agent.id}", transaction_id: "#{SecureRandom.uuid}__#{ticket.display_id}" }] })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['contact_infos'].length).to be(3)
      end

      it 'should not return contacts with ticket and account placeholders' do
        placeholder_tags = ['{{ticket.requester.first_name}}', '{{service_desk_name}}']
        @request.headers['Authorization'] = jwt_token(payload: payload_with_contact_privileges(payload_data: { placeholder_tags: placeholder_tags }))
        post :bulk_contacts, construct_params({ contacts: [ { id: "#{@agent.id}", transaction_id: Time.now.to_i } ] })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end
    end
  end
end
