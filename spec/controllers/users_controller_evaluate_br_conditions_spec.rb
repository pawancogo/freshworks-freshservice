# frozen_string_literal: true
require 'spec_helper'

RSpec.describe UsersController do
  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
  end

  describe '#evaluate_br_conditions' do
    let(:email) { "#{first_name}.#{last_name}@freshservice.com" }
    let(:first_name) { Faker::Name.first_name }
    let(:last_name) { Faker::Name.last_name }
    let(:params) { { user_email: email, br_ids: business_rule.id.to_s, evaluate_on: 'requested_for' } }

    context 'when conditions are satisfied (ANY)' do
      let(:business_rule) { create_business_rule(any_or_all: :any) }

      it 'returns the correct JSON output' do
        post :create, params: { user: { name: first_name, email: email, time_zone: 'Chennai', language: 'en' } }
        post :evaluate_br_conditions, params: params

        expect(response).to have_http_status(:success)
        parsed_output = JSON.parse(response.body)
        expect(parsed_output.keys).to contain_exactly(business_rule.id.to_s)
        expect(parsed_output[business_rule.id.to_s]).to match_array([nil, true])
      end
    end

    context 'when conditions are satisfied (ALL)' do
      let(:business_rule) { create_business_rule(any_or_all: :all) }

      it 'returns the correct JSON output' do
        post :create, params: { user: { name: first_name, email: email, time_zone: 'Chennai', language: 'en' } }
        post :evaluate_br_conditions, params: params

        expect(response).to have_http_status(:success)
        parsed_output = JSON.parse(response.body)
        expect(parsed_output.keys).to contain_exactly(business_rule.id.to_s)
        expect(parsed_output[business_rule.id.to_s]).to match_array([nil, true, nil, nil, true])
      end
    end

    context 'when user_email is missing' do
      it 'returns unprocessable_entity with "Missing required parameters" error' do
        post :evaluate_br_conditions, params: { br_ids: '1,2,3' }

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['error']).to eq('Missing required parameters')
      end
    end

    context 'when br_ids is missing' do
      it 'returns unprocessable_entity with "Missing required parameters" error' do
        post :evaluate_br_conditions, params: { user_email: 'test@example.com' }

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['error']).to eq('Missing required parameters')
      end
    end

    context 'when evaluate_on is missing' do
      it 'returns unprocessable_entity with "Missing required parameters" error' do
        post :evaluate_br_conditions, params: { user_email: 'test@example.com', br_ids: '1,2,3' }

        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['error']).to eq('Missing required parameters')
      end
    end

    context 'when no entity found for user_email' do
      it 'returns unprocessable_entity error' do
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
    { "name": 'email', "value": email, "operator": 'contains', "field_type": 'default_email', "evaluate_on": 'current_user' }
  end

  def first_name_condition
    { "name": 'first_name', "value": first_name, "operator": 'contains', "field_type": 'default_first_name', "evaluate_on": 'requested_for' }
  end

  def phone_condition
    { "name": 'phone', "value": '1234', "operator": 'contains', "field_type": 'default_phone', "evaluate_on": 'requester' }
  end

  def example_email_condition
    { "name": 'email', "value": 'example', "operator": 'contains', "field_type": 'default_email', "evaluate_on": 'requester' }
  end

  def last_name_condition
    { "name": 'email', "value": last_name, "operator": 'contains', "field_type": 'default_email', "evaluate_on": 'requested_for' }
  end
end
