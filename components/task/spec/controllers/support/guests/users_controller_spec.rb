# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Support::Guests::UsersController, type: :controller do
  routes { Task::Engine.routes }
  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
  end

  describe '#Unit Test Cases for current_user' do
    context 'when referer contains a token' do
      it 'resolves user from the JWT token in referer' do
        token = JWT.encode({ account_id: @account.id, user_id: @agent.id }, Helpdesk::SECRET_2)
        request.headers['Referer'] = "http://example.com?token=#{token}"
        result = controller.current_user
        expect(result).to be_present
        expect(result.id).to eq(@agent.id)
      end
    end

    context 'when referer does not contain a token' do
      it 'falls back to super' do
        request.headers['Referer'] = 'http://example.com'
        result = controller.current_user
        expect(result).to be_present
        expect(result.id).to eq(@agent.id)
      end
    end

    context 'when referer is nil' do
      it 'falls back to super' do
        request.headers['Referer'] = nil
        result = controller.current_user
        expect(result).to be_present
        expect(result.id).to eq(@agent.id)
      end
    end
  end

  describe '#evaluate_br_conditions' do
    let(:first_name) { 'jrreq' }
    let(:last_name) { 'jrrcv' }
    let(:requester_email) { 'jrreq.jrrcv@freshservice.com' }
    let(:requested_for_email) { 'jrrcv.requestedfor@freshservice.com' }
    let!(:requester_user) { add_new_user(@account, email: requester_email, name: first_name, time_zone: 'Chennai', language: 'en') }
    let!(:requested_for_user) { add_new_user(@account, email: requested_for_email, name: last_name, time_zone: 'Chennai', language: 'en') }

    context 'with direct user_email param' do
      context 'when conditions are satisfied (ANY)' do
        let(:business_rule) { create_business_rule(any_or_all: :any) }

        it 'returns the correct JSON output' do
          post :evaluate_br_conditions, params: { user_email: requester_email, br_ids: business_rule.id.to_s, evaluate_on: 'requested_for' }
          expect(response).to have_http_status(:success)
          parsed_output = JSON.parse(response.body)
          expect(parsed_output.keys).to contain_exactly(business_rule.id.to_s)
          expect(parsed_output[business_rule.id.to_s]).to match_array([nil, true])
        end
      end

      context 'when conditions are satisfied (ALL)' do
        let(:business_rule) { create_business_rule(any_or_all: :all) }

        it 'returns the correct JSON output' do
          post :evaluate_br_conditions, params: { user_email: requester_email, br_ids: business_rule.id.to_s, evaluate_on: 'requested_for' }
          expect(response).to have_http_status(:success)
          parsed_output = JSON.parse(response.body)
          expect(parsed_output.keys).to contain_exactly(business_rule.id.to_s)
          expect(parsed_output[business_rule.id.to_s]).to match_array([nil, true, nil, nil, true])
        end
      end
    end

    context 'with source param (journey request flow)' do
      before do
        @account.enable_esm_jnys_br_for_sr_items!
        organisation = Organisation.create!(name: 'Test Org', org_uid: SecureRandom.hex(10), domain: 'test.staging.myfreshworks.dev')
        OrgAccount.create!(account_id: @account.id, org_id: organisation.id)
        @account.clear_organisation_from_cache
      end

      after do
        @account.clear_esm_jnys_br_for_sr_items!
        OrgAccount.where(account_id: @account.id).destroy_all
        @account.clear_organisation_from_cache
      end

      context 'Verify Business Rule execution on Requested For conditions in guest user portal TC-61803004' do
        let(:business_rule) { create_business_rule_for_email(requested_for_email, evaluate_on: 'requested_for', any_or_all: :any) }

        it 'fetches requested_for email from journey request and evaluates' do
          post :evaluate_br_conditions, params: {
            source: { type: 'journey_request', id: '42' },
            br_ids: business_rule.id.to_s,
            evaluate_on: 'requested_for'
          }
          expect(response).to have_http_status(:success)
          parsed_output = JSON.parse(response.body)
          expect(parsed_output.keys).to contain_exactly(business_rule.id.to_s)
          expect(parsed_output[business_rule.id.to_s]).to include(true)
        end
      end

      context 'Verify Business Rule execution on Requester conditions in guest user portal 	TC-61803002' do
        let(:business_rule) { create_business_rule_for_email(requester_email, evaluate_on: 'requester', any_or_all: :any) }

        it 'fetches requester email from journey request and evaluates' do
          post :evaluate_br_conditions, params: {
            source: { type: 'journey_request', id: '42' },
            br_ids: business_rule.id.to_s,
            evaluate_on: 'requester'
          }
          expect(response).to have_http_status(:success)
          parsed_output = JSON.parse(response.body)
          expect(parsed_output.keys).to contain_exactly(business_rule.id.to_s)
          expect(parsed_output[business_rule.id.to_s]).to include(true)
        end
      end

      context 'when requested_for_id is nil in journey request' do
        let(:business_rule) { create_business_rule_for_email(requester_email, evaluate_on: 'requested_for', any_or_all: :any) }

        it 'falls back to requester email for requested_for evaluation' do
          post :evaluate_br_conditions, params: {
            source: { type: 'journey_request', id: '43' },
            br_ids: business_rule.id.to_s,
            evaluate_on: 'requested_for'
          }
          expect(response).to have_http_status(:success)
          parsed_output = JSON.parse(response.body)
          expect(parsed_output.keys).to contain_exactly(business_rule.id.to_s)
          expect(parsed_output[business_rule.id.to_s]).to include(true)
        end
      end

      context 'when requester_id does not match any user in users list' do
        it 'returns unprocessable_entity since requester email is nil' do
          post :evaluate_br_conditions, params: {
            source: { type: 'journey_request', id: '44' },
            br_ids: '1',
            evaluate_on: 'requester'
          }
          expect(response).to have_http_status(:unprocessable_entity)
          expect(JSON.parse(response.body)['error']).to eq('Missing required parameters')
        end
      end

      context 'when journey service returns blank response' do
        it 'returns unprocessable_entity since email cannot be resolved' do
          post :evaluate_br_conditions, params: {
            source: { type: 'journey_request', id: '999' },
            br_ids: '1',
            evaluate_on: 'requester'
          }
          expect(response).to have_http_status(:unprocessable_entity)
          expect(JSON.parse(response.body)['error']).to eq('Missing required parameters')
        end
      end

      context 'when journey response has no users key' do
        it 'returns unprocessable_entity since email cannot be resolved' do
          post :evaluate_br_conditions, params: {
            source: { type: 'journey_request', id: '45' },
            br_ids: '1',
            evaluate_on: 'requester'
          }
          expect(response).to have_http_status(:unprocessable_entity)
          expect(JSON.parse(response.body)['error']).to eq('Missing required parameters')
        end
      end

      context 'when journey response has empty journey_requests' do
        it 'returns unprocessable_entity since email cannot be resolved' do
          post :evaluate_br_conditions, params: {
            source: { type: 'journey_request', id: '46' },
            br_ids: '1',
            evaluate_on: 'requester'
          }
          expect(response).to have_http_status(:unprocessable_entity)
          expect(JSON.parse(response.body)['error']).to eq('Missing required parameters')
        end
      end

      context 'when source type is not journey_request' do
        it 'does not fetch email from source and returns missing parameters' do
          post :evaluate_br_conditions, params: {
            source: { type: 'ticket', id: '42' },
            br_ids: '1',
            evaluate_on: 'requester'
          }
          expect(response).to have_http_status(:unprocessable_entity)
          expect(JSON.parse(response.body)['error']).to eq('Missing required parameters')
        end
      end

      context 'when source id is missing' do
        it 'does not fetch email from source and returns missing parameters' do
          post :evaluate_br_conditions, params: {
            source: { type: 'journey_request' },
            br_ids: '1',
            evaluate_on: 'requester'
          }
          expect(response).to have_http_status(:unprocessable_entity)
          expect(JSON.parse(response.body)['error']).to eq('Missing required parameters')
        end
      end
    end

    context 'without esm_jnys_br_for_sr_items flag' do
      before do
        @account.clear_esm_jnys_br_for_sr_items!
      end

      it 'does not resolve email from source and returns missing parameters' do
        post :evaluate_br_conditions, params: {
          source: { type: 'journey_request', id: '42' },
          br_ids: '1',
          evaluate_on: 'requester'
        }
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['error']).to eq('Missing required parameters')
      end
    end

    context 'validation cases' do
      it 'returns unprocessable_entity when user_email is missing' do
        post :evaluate_br_conditions, params: { br_ids: '1,2,3' }
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['error']).to eq('Missing required parameters')
      end

      it 'returns unprocessable_entity when br_ids is missing' do
        post :evaluate_br_conditions, params: { user_email: 'test@example.com' }
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['error']).to eq('Missing required parameters')
      end

      it 'returns unprocessable_entity when evaluate_on is missing' do
        post :evaluate_br_conditions, params: { user_email: 'test@example.com', br_ids: '1,2,3' }
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['error']).to eq('Missing required parameters')
      end

      it 'returns unprocessable_entity when no entity found for user_email' do
        non_existing_email = 'non_existing_email@example.com'
        post :evaluate_br_conditions, params: { user_email: non_existing_email, br_ids: '9', evaluate_on: 'current_user' }
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['error']).to eq("Entity not found for user_email #{non_existing_email}")
      end
    end
  end

  private

  def create_business_rule(option_params = {})
    condition_data = option_params[:condition_data] || { option_params[:any_or_all] || :all => conditions }
    defaults = build_default_options(option_params, condition_data)

    option_params.delete(:any_or_all)
    business_rule = @account.business_rules.build(defaults.merge(option_params))
    set_business_rule_defaults(business_rule, option_params)

    business_rule.save!
    business_rule
  end

  def create_business_rule_for_email(email_value, option_params = {})
    evaluate_on = option_params.delete(:evaluate_on) || 'requested_for'
    email_cond = { 'name': 'email', 'value': email_value, 'operator': 'contains', 'field_type': 'default_email', 'evaluate_on': evaluate_on }
    condition_data = { option_params[:any_or_all] || :all => [email_cond] }
    defaults = build_default_options(option_params, condition_data)

    option_params.delete(:any_or_all)
    business_rule = @account.business_rules.build(defaults.merge(option_params))
    set_business_rule_defaults(business_rule, option_params)

    business_rule.save!
    business_rule
  end

  def build_default_options(option_params, condition_data)
    {
      name: option_params[:name] || Faker::Lorem.words(number: 10).join(' '),
      description: option_params[:description] || Faker::Lorem.paragraph,
      module_type: BusinessRules::Constants::MODULE_TYPE[:service_request],
      user_type: BusinessRules::Constants::USER_TYPE[:both],
      form_type: BusinessRules::Constants::FORM_TYPE[:both],
      state: BusinessRules::Constants::STATE[:active],
      rule_type: BusinessRules::Constants::RULE_TYPE[:client_side],
      flags: BusinessRules::Constants::FLAGS[:is_reversible],
      rule_data: option_params[:rule_data] || { action_data: {}, condition_data: condition_data }
    }
  end

  def set_business_rule_defaults(business_rule, option_params)
    business_rule.position = option_params[:position] || 1
    business_rule.workspace_id = option_params[:workspace_id] || Workspace.primary_workspace_display_id
  end

  def conditions
    [
      email_condition,
      first_name_condition,
      phone_condition,
      example_email_condition,
      last_name_condition
    ]
  end

  def email_condition
    { 'name': 'email', 'value': requester_email, 'operator': 'contains', 'field_type': 'default_email', 'evaluate_on': 'current_user' }
  end

  def first_name_condition
    { 'name': 'first_name', 'value': first_name, 'operator': 'contains', 'field_type': 'default_first_name', 'evaluate_on': 'requested_for' }
  end

  def phone_condition
    { 'name': 'phone', 'value': '1234', 'operator': 'contains', 'field_type': 'default_phone', 'evaluate_on': 'requester' }
  end

  def example_email_condition
    { 'name': 'email', 'value': 'example', 'operator': 'contains', 'field_type': 'default_email', 'evaluate_on': 'requester' }
  end

  def last_name_condition
    { 'name': 'email', 'value': last_name, 'operator': 'contains', 'field_type': 'default_email', 'evaluate_on': 'requested_for' }
  end
end
