# frozen_string_literal: true

require 'integration_spec_helper'
require 'risk_profiles'

RSpec.describe 'API Risk Profiles', type: :request do
  before_all do
    make_account_current
    @user = create(:user_agent)
    @workspace = Workspace.primary_workspace
  end

  let(:user) { @user }
  let(:workspace) { @workspace }
  let(:error_messages) { ErrorConstants::ERROR_MESSAGES }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(user)
    }
  end

  def api_path
    "/api/_/ws/#{workspace.display_id}/risk-profiles"
  end

  def activate_profile_path(profile_id)
    "#{api_path}/#{profile_id}/activate-profile"
  end

  def save_draft_path(profile_id)
    "#{api_path}/#{profile_id}/save-draft"
  end

  def valid_create_params
    {
      name: 'New Risk Profile',
      description: 'Description',
      module_type: 'change',
      status: 'active',
      config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50, 'status' => 50 } },
      score_conditions: {
        'field_conditions' => {
          'subject' => {
            'condition_groups' => [
              { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }
            ]
          },
          'status' => {
            'condition_groups' => [
              { 'match_type' => 'any', 'score' => 1, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }
            ]
          }
        }
      }
    }
  end

  def duplicate_risk_profile_name_message(name)
    I18n.t('js_translations.employee_onboarding.errors.name_already_exists', field_name: name.to_s.strip)
  end

  before do
    allow_any_instance_of(Workspace::Path::WebPath).to receive(:matches?).and_return(true)
    allow_any_instance_of(RiskProfiles::RiskProfilesController).to receive(:check_privilege).and_return(true)
  end

  describe 'POST /api/_/ws/:workspace_id/risk-profiles' do
    it 'creates a risk profile with valid params' do
      post api_path, params: { risk_profile: valid_create_params }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      expect(json).to have_key('risk_profile')
      expect(json['risk_profile']['name']).to eq('New Risk Profile')
      expect(json['risk_profile']['id']).to be_present
    end

    it 'Verify creating new risk profile with atleast a single parameter and a score' do
      payload = valid_create_params.merge(
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 100 } },
        score_conditions: {
          'field_conditions' => {
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }
              ]
            }
          }
        }
      )
      post api_path, params: { risk_profile: payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      expect(json).to have_key('risk_profile')
      profile = json['risk_profile']
      expect(profile['id']).to be_present
      expect(profile).to include(
        'name' => 'New Risk Profile',
        'config' => { 'type' => 1, 'weightage_distribution' => { 'subject' => 100 } },
        'score_conditions' => {
          'field_conditions' => {
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }
              ]
            }
          }
        }
      )
    end

    it 'Verify unique title requirement for new profiles and error message' do
      post api_path, params: { risk_profile: valid_create_params.merge(name: 'Risk Profile Title') }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      expect(json['risk_profile']['name']).to eq('Risk Profile Title')

      post api_path, params: { risk_profile: valid_create_params.merge(name: 'Risk Profile Title') }.to_json, headers: headers
      expect(response.code).to eq('400')

      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('name')
      expect(json['errors'][0]['message']).to include(duplicate_risk_profile_name_message('Risk Profile Title'))
    end

    describe 'name uniqueness' do
      def draft_create_params(name:)
        valid_create_params.merge(
          name: name,
          status: 'draft',
          config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50 } },
          score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] } } }
        )
      end

      def expect_name_conflict_error(conflicting_name:)
        expect(response.code).to eq('400')
        expected_message = duplicate_risk_profile_name_message(conflicting_name)
        errors = JSON.parse(response.body)['errors'] || []
        expect(errors).to be_present
        expect(errors.first['field']).to include('name')
        expect(errors.first['message']).to include(expected_message)
      end

      it 'does not allow two active risk profiles with the same name (second returns error)' do
        name = "Active same name #{SecureRandom.hex(4)}"
        post api_path, params: { risk_profile: valid_create_params.merge(name: name) }.to_json, headers: headers
        expect(response).to have_http_status(:created)

        post api_path, params: { risk_profile: valid_create_params.merge(name: name) }.to_json, headers: headers
        expect_name_conflict_error(conflicting_name: name)
      end

      it 'does not allow two draft risk profiles with the same name (second returns error)' do
        name = "Draft same name #{SecureRandom.hex(4)}"
        post api_path, params: { risk_profile: draft_create_params(name: name) }.to_json, headers: headers
        expect(response).to have_http_status(:created)

        post api_path, params: { risk_profile: draft_create_params(name: name) }.to_json, headers: headers
        expect_name_conflict_error(conflicting_name: name)
      end

      it 'does not allow active then standalone draft with same name (draft returns error)' do
        name = "Active then draft same #{SecureRandom.hex(4)}"
        post api_path, params: { risk_profile: valid_create_params.merge(name: name) }.to_json, headers: headers
        expect(response).to have_http_status(:created)

        post api_path, params: { risk_profile: draft_create_params(name: name) }.to_json, headers: headers
        expect_name_conflict_error(conflicting_name: name)
      end

      it 'does not allow draft then active with same name (active returns error)' do
        name = "Draft then active same #{SecureRandom.hex(4)}"
        post api_path, params: { risk_profile: draft_create_params(name: name) }.to_json, headers: headers
        expect(response).to have_http_status(:created)

        post api_path, params: { risk_profile: valid_create_params.merge(name: name) }.to_json, headers: headers
        expect_name_conflict_error(conflicting_name: name)
      end

      it 'does not allow creating an active with the same name as an existing standalone draft (returns error)' do
        draft_name = "Standalone draft blocks active same name #{SecureRandom.hex(4)}"
        post api_path, params: { risk_profile: draft_create_params(name: draft_name) }.to_json, headers: headers
        expect(response).to have_http_status(:created)

        post api_path, params: { risk_profile: valid_create_params.merge(name: draft_name) }.to_json, headers: headers
        expect_name_conflict_error(conflicting_name: draft_name)
      end

      it 'allows updating active name to match its child draft name (draft created via save-draft)' do
        active_name = "Active then draft diff name #{SecureRandom.hex(4)}"
        post api_path, params: { risk_profile: valid_create_params.merge(name: active_name) }.to_json, headers: headers
        expect(response).to have_http_status(:created)
        active_id = JSON.parse(response.body)['risk_profile']['id']
        draft_name = "Draft distinct name #{SecureRandom.hex(4)}"
        put save_draft_path(active_id), params: { risk_profile: valid_create_params.merge(
          name: draft_name,
          description: 'child draft',
          status: 'active',
          config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50 } },
          score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] } } }
        ) }.to_json, headers: headers
        expect(response).to have_http_status(:ok)

        put "#{api_path}/#{active_id}", params: { risk_profile: valid_create_params.merge(name: draft_name) }.to_json, headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['risk_profile']['name']).to eq(draft_name)
      end

      it 'does not allow two active risk profiles with same name case insensitive (second returns error)' do
        name = "Case Insensitive #{SecureRandom.hex(4)}"
        post api_path, params: { risk_profile: valid_create_params.merge(name: name) }.to_json, headers: headers
        expect(response).to have_http_status(:created)

        post api_path, params: { risk_profile: valid_create_params.merge(name: name.upcase) }.to_json, headers: headers
        expect_name_conflict_error(conflicting_name: name.upcase)
      end
    end

    it 'Verify optional description field for new profiles with nil description' do
      post api_path, params: { risk_profile: valid_create_params.merge(name: "Risk Profile nil desc #{SecureRandom.hex(4)}", description: nil) }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      expect(json['risk_profile']['id']).to be_present
      expect(json['risk_profile']['description']).to eq('')
    end

    it 'Verify optional description field for new profiles with empty description' do
      post api_path, params: { risk_profile: valid_create_params.merge(name: "Risk Profile empty desc #{SecureRandom.hex(4)}", description: '') }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      expect(json['risk_profile']['description']).to eq('')
    end

    it 'Verify risk profile creation fails if mismatched score conditions and weightage distribution are present for manual weights' do
      payload = valid_create_params.merge(
        name: "Missing score rule manual #{SecureRandom.hex(4)}",
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 30, 'status' => 70 } },
        score_conditions: {
          'field_conditions' => {
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }
              ]
            }
          }
        }
      )
      post api_path, params: { risk_profile: payload }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
    end

    it 'Verify risk profile creation fails if mismatched score conditions and weightage distribution are present for equal weights' do
      payload = valid_create_params.merge(
        name: "Missing score rule equal #{SecureRandom.hex(4)}",
        config: { 'type' => 2, 'weightage_distribution' => { 'subject' => 1, 'status' => 1 } },
        score_conditions: {
          'field_conditions' => {
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }
              ]
            }
          }
        }
      )
      post api_path, params: { risk_profile: payload }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
    end

    it 'Verify risk profile creation failure if name is not present' do
      post api_path, params: { risk_profile: valid_create_params.merge(name: '') }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('name')
      expect(json['errors'][0]['message']).to include(error_messages[:blank])
    end

    it 'Verify risk profile creation failure if config is not present' do
      post api_path, params: { risk_profile: valid_create_params.except(:config) }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('config')
      expect(json['errors'][0]['message']).to include(error_messages[:blank])
    end

    it 'Verify risk profile creation failure if score_conditions is not present' do
      post api_path, params: { risk_profile: valid_create_params.except(:score_conditions) }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('score_conditions')
      expect(json['errors'][0]['message']).to include(error_messages[:blank])
    end

    it 'Verify risk profile creation failure if config is empty string' do
      post api_path, params: { risk_profile: valid_create_params.merge(config: '') }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('config')
    end

    it 'Verify risk profile creation failure if score_conditions is empty string' do
      post api_path, params: { risk_profile: valid_create_params.merge(score_conditions: '') }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('score_conditions')
    end

    it 'Verify risk profile creation failure if module_type is not present' do
      post api_path, params: { risk_profile: valid_create_params.merge(module_type: 'invalid_module') }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('module_type')
      expect(json['errors'][0]['message']).to include((error_messages[:not_included] % { list: 'change' }))
    end

    it 'Verify risk profile creation failure if status is not present' do
      post api_path, params: { risk_profile: valid_create_params.merge(status: 'invalid_status') }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('status')
      expect(json['errors'][0]['message']).to include((error_messages[:not_included] % { list: 'active,draft' }))
    end

    it 'Verify error message for invalid score value with negative score' do
      payload = valid_create_params.merge(
        name: "Negative score #{SecureRandom.hex(4)}",
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50, 'status' => 50 } },
        score_conditions: {
          'field_conditions' => {
            'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] },
            'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => -5, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] }
          }
        }
      )
      post api_path, params: { risk_profile: payload }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('score_conditions')
      expect(json['errors'][0]['message']).to include((error_messages[:min_max_exceeded] % { min_value: 0, max_value: 10 }))
    end

    it 'Verify error message for invalid score value with score greater than 10' do
      payload = valid_create_params.merge(
        name: "Score above 10 #{SecureRandom.hex(4)}",
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50, 'status' => 50 } },
        score_conditions: {
          'field_conditions' => {
            'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] },
            'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 15, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] }
          }
        }
      )
      post api_path, params: { risk_profile: payload }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('score_conditions')
      expect(json['errors'][0]['message']).to include((error_messages[:min_max_exceeded] % { min_value: 0, max_value: 10 }))
    end

    it 'Verify error message for missing score value' do
      payload = valid_create_params.merge(
        name: "Missing score #{SecureRandom.hex(4)}",
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50, 'status' => 50 } },
        score_conditions: {
          'field_conditions' => {
            'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] },
            'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] }
          }
        }
      )
      post api_path, params: { risk_profile: payload }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('score_conditions')
      expect(json['errors'][0]['message']).to include(error_messages[:not_a_number])
    end

    it 'Verify saving risk profile with special characters in title and description' do
      special_name = "Risk @#$%^&*()_+-={}[]|\\:\";~?,./ Profile #{SecureRandom.hex(4)}"
      special_description = 'Desc @#$%^&*()_+-={}[]|\\:";~?,./ with special chars'
      payload = valid_create_params.merge(name: special_name, description: special_description)
      post api_path, params: { risk_profile: payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      profile = json['risk_profile']
      expect(profile['name']).to eq(special_name)
      expect(profile['description']).to eq(special_description)
    end

    it 'Verify sum of weights across all parameters equals 100 for manual weights' do
      payload = valid_create_params.merge(
        name: "Weights exceed 100 #{SecureRandom.hex(4)}",
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 60, 'status' => 50 } },
        score_conditions: {
          'field_conditions' => {
            'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] },
            'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] }
          }
        }
      )
      post api_path, params: { risk_profile: payload }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['message']).to include(error_messages[:invalid])
    end

    it 'Verify saving a risk profile as draft with no parameters configured' do
      payload = { name: "Draft no params #{SecureRandom.hex(4)}", description: 'Draft with no parameters', module_type: 'change', status: 'draft',
                  config: { 'type' => 1, 'weightage_distribution' => {} }, score_conditions: { 'field_conditions' => {} } }
      post api_path, params: { risk_profile: payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      expect(json['risk_profile']['status']).to eq('draft')
    end

    it 'Verify saving a risk profile as draft with parameters but no scoring rules' do
      payload = { name: "Draft no scoring #{SecureRandom.hex(4)}", description: 'Draft with params but no scoring rules', module_type: 'change', status: 'draft',
                  config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50, 'status' => 50 } }, score_conditions: { 'field_conditions' => {} } }
      post api_path, params: { risk_profile: payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      profile = json['risk_profile']
      expect(profile).to include('status' => 'draft', 'config' => { 'type' => 1, 'weightage_distribution' => { 'subject' => 50, 'status' => 50 } })
    end

    it 'Verify saving a risk profile as draft with incomplete distributed weights' do
      payload = { name: "Draft incomplete weights #{SecureRandom.hex(4)}", module_type: 'change', status: 'draft',
                  config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50 } },
                  score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] } } } }
      post api_path, params: { risk_profile: payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      profile = json['risk_profile']
      expect(profile).to include('status' => 'draft')
      expect(profile['config']['weightage_distribution']).to eq({ 'subject' => 50 })
    end

    it 'Verify saving a risk profile as draft with total weight not summing to 100' do
      payload = { name: "Draft bad sum #{SecureRandom.hex(4)}", module_type: 'change', status: 'draft',
                  config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 30, 'status' => 40 } },
                  score_conditions: { 'field_conditions' => {
                    'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] },
                    'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] }
                  } } }
      post api_path, params: { risk_profile: payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      expect(json['risk_profile']).to include('status' => 'draft', 'config' => { 'type' => 1, 'weightage_distribution' => { 'subject' => 30, 'status' => 40 } })
    end

    it 'Verify draft risk profile requires unique name across draft profiles' do
      draft_name = "Draft unique name #{SecureRandom.hex(4)}"
      draft_payload = valid_create_params.merge(name: draft_name, status: 'draft',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50 } },
        score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] } } })
      post api_path, params: { risk_profile: draft_payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)

      post api_path, params: { risk_profile: draft_payload }.to_json, headers: headers
      expect(response.code).to eq('400')
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('name')
      expect(json['errors'][0]['message']).to include(duplicate_risk_profile_name_message(draft_name))
    end

    it 'Verify draft risk profile requires unique name across active profiles' do
      active_name = "Active unique name #{SecureRandom.hex(4)}"
      post api_path, params: { risk_profile: valid_create_params.merge(name: active_name) }.to_json, headers: headers
      expect(response).to have_http_status(:created)

      draft_payload = valid_create_params.merge(name: active_name, status: 'draft',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50 } },
        score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] } } })
      post api_path, params: { risk_profile: draft_payload }.to_json, headers: headers
      expect(response.code).to eq('400')
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('name')
      expect(json['errors'][0]['message']).to include(duplicate_risk_profile_name_message(active_name))
    end

    it 'Verify maximum character limit for title field' do
      payload = valid_create_params.merge(name: 'a' * 256)
      post api_path, params: { risk_profile: payload }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('name')
    end

    it 'Verify maximum character limit for description field' do
      payload = valid_create_params.merge(name: "Long desc #{SecureRandom.hex(4)}", description: 'a' * 65_536)
      post api_path, params: { risk_profile: payload }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('description')
    end

    it 'Verify error when weightage_distribution has a float value' do
      payload = valid_create_params.merge(name: "Float weight #{SecureRandom.hex(4)}",
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50.5, 'status' => 49.5 } },
        score_conditions: { 'field_conditions' => {
          'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] },
          'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] }
        } })
      post api_path, params: { risk_profile: payload }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
    end

    it 'Verify error when weightage_distribution has a value greater than 100' do
      payload = valid_create_params.merge(name: "Weight over 100 #{SecureRandom.hex(4)}",
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 150 } },
        score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] } } })
      post api_path, params: { risk_profile: payload }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
    end

    it 'Verify error when weightage_distribution has a negative value' do
      payload = valid_create_params.merge(name: "Negative weight #{SecureRandom.hex(4)}",
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => -10, 'status' => 110 } },
        score_conditions: { 'field_conditions' => {
          'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] },
          'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] }
        } })
      post api_path, params: { risk_profile: payload }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
    end

    it 'Verify creating a standalone draft risk profile' do
      draft_payload = valid_create_params.merge(name: "Standalone Draft #{SecureRandom.hex(4)}", status: 'draft')
      post api_path, params: { risk_profile: draft_payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      profile = json['risk_profile']
      expect(profile['status']).to eq('draft')
      expect(profile['published_risk_profile_id']).to be_nil
    end

    it 'Verify saving a risk profile as draft with incompletely configured scoring rule' do
      payload = { name: "Draft incomplete scoring #{SecureRandom.hex(4)}", description: 'Draft with scoring rule missing conditions', module_type: 'change', status: 'draft',
                  config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50, 'status' => 50 } },
                  score_conditions: { 'field_conditions' => {
                    'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] },
                    'status' => { 'condition_groups' => [{ 'match_type' => 'any' }] }
                  } } }
      post api_path, params: { risk_profile: payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      expect(json['risk_profile']['status']).to eq('draft')
    end

    it 'Verify error message when trying to save a profile with duplicate parameter names' do
      payload = valid_create_params.merge(name: "Duplicate param #{SecureRandom.hex(4)}",
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50, 'status' => 50 } },
        score_conditions: { 'field_conditions' => {
          'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] },
          'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'y' }] }] }
        } })
      post api_path, params: { risk_profile: payload }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
    end

    it 'Verify error message when trying to save a profile with duplicate parameter names in score_conditions' do
      payload = valid_create_params.merge(name: "Duplicate weightage param #{SecureRandom.hex(4)}",
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 60, 'status' => 40 } },
        score_conditions: { 'field_conditions' => {
          'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] },
          'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] }
        } })
      post api_path, params: { risk_profile: payload }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
    end

    it 'Verify error when config type is neither 1 nor 2' do
      payload = valid_create_params.merge(name: "Invalid type #{SecureRandom.hex(4)}", config: { 'type' => 5, 'weightage_distribution' => { 'subject' => 50, 'status' => 50 } })
      post api_path, params: { risk_profile: payload }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('config')
      expect(json['errors'][0]['message']).to include(error_messages[:inclusion])
    end

    it 'Verify same name is allowed in different workspaces' do
      profile_name = "Cross workspace profile #{SecureRandom.hex(4)}"

      post api_path, params: { risk_profile: valid_create_params.merge(name: profile_name) }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      expect(json['risk_profile']['name']).to eq(profile_name)

      account = user.account
      account.make_current
      second_workspace = account.workspaces.create!(
        name: "Second WS #{SecureRandom.hex(4)}",
        account_id: account.id,
        state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )

      post "/api/_/ws/#{second_workspace.display_id}/risk-profiles", params: { risk_profile: valid_create_params.merge(name: profile_name) }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      expect(json['risk_profile']['name']).to eq(profile_name)
      expect(json['risk_profile']['workspace_id']).to eq(second_workspace.display_id)
    end

    it 'Verify error response when save fails at model level' do
      allow_any_instance_of(RiskProfiles::RiskProfiles::CreateService).to receive(:call).and_return({ success: false, errors: { name: ['save failed'] } })

      post api_path, params: { risk_profile: valid_create_params.merge(name: "Save fail #{SecureRandom.hex(4)}") }.to_json, headers: headers
      expect(response).not_to have_http_status(:created)
    end
  end

  describe 'GET /api/_/ws/:workspace_id/risk-profiles/:id' do
    it 'returns config and score_conditions with key order preserved (reverse-alphabetical keys vs JSON sort)' do
      # Keys are intentionally ordered zzz → mmm → aaa so alphabetical sort would be aaa, mmm, zzz.
      # If order were lost and hashes were sorted by key name, expectations below would fail.
      name = "Key order profile #{SecureRandom.hex(4)}"
      payload = {
        name: name,
        description: 'Key order test',
        module_type: 'change',
        status: 'active',
        config: {
          'weightage_distribution' => {
            'zzz_field' => 34,
            'mmm_field' => 33,
            'aaa_field' => 33
          },
          'type' => 1
        },
        score_conditions: {
          'field_conditions' => {
            'zzz_field' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'zzz_field', 'operator' => 'contains', 'value' => 'x' }] }
              ]
            },
            'mmm_field' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'mmm_field', 'operator' => 'contains', 'value' => 'x' }] }
              ]
            },
            'aaa_field' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'aaa_field', 'operator' => 'contains', 'value' => 'x' }] }
              ]
            }
          }
        }
      }
      post api_path, params: { risk_profile: payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      profile_id = JSON.parse(response.body)['risk_profile']['id']

      get "#{api_path}/#{profile_id}", headers: headers
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      rp = json['risk_profile']
      expect(rp['name']).to eq(name)

      # Top-level config: insertion order is weightage_distribution then type (alphabetical would be type, weightage_distribution).
      expect(rp['config'].keys).to eq(%w[weightage_distribution type])
      expect(rp['config']['weightage_distribution'].keys).to eq(%w[zzz_field mmm_field aaa_field])

      expect(rp['score_conditions']['field_conditions'].keys).to eq(%w[zzz_field mmm_field aaa_field])
    end

    it 'returns the risk profile' do
      profile = workspace.change_risk_profiles.create!(valid_create_params.merge(workspace_id: workspace.display_id))
      get "#{api_path}/#{profile.id}", headers: headers
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json).to have_key('risk_profile')
      expect(json['risk_profile']['id']).to eq(profile.id)
    end

    it 'returns associated_policy_count on show when risk policies reference the profile' do
      profile = workspace.change_risk_profiles.create!(valid_create_params.merge(
        name: "Profile for show count #{SecureRandom.hex(4)}", workspace_id: workspace.display_id
      ))
      action_data = {
        'risk_assessment_sources' => {
          'risk_profile' => { 'enabled' => true, 'id' => profile.id }
        }
      }
      policy_params = {
        name: "Policy for show count #{SecureRandom.hex(4)}",
        module_type: :change,
        policy_type: :risk_policy,
        status: :published,
        workspace_id: workspace.display_id,
        active: true,
        position: 1
      }
      policy_one = Policy::Change::RiskPolicy.create!(policy_params.merge(name: "Policy One #{SecureRandom.hex(4)}"))
      policy_one.policy_detail.update!(action_data: action_data)
      policy_two = Policy::Change::RiskPolicy.create!(policy_params.merge(
        name: "Policy Two #{SecureRandom.hex(4)}",
        active: false
      ))
      policy_two.policy_detail.update!(action_data: action_data)

      get "#{api_path}/#{profile.id}", headers: headers
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json).to have_key('risk_profile')
      expect(json['risk_profile']['id']).to eq(profile.id)
      expect(json['risk_profile']['associated_policy_count']).to eq(2)
    end
  end

  describe 'GET /api/_/ws/:workspace_id/risk-profiles/:id/fetch-associated-policies' do
    it 'returns published policies associated with the risk profile (active and inactive; not draft)' do
      # Create risk profile via API
      post api_path, params: { risk_profile: valid_create_params.merge(name: "Profile for associated policies #{SecureRandom.hex(4)}") }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      risk_profile = workspace.change_risk_profiles.find(JSON.parse(response.body)['risk_profile']['id'])
      risk_profile_id = risk_profile.id

      # Create two published risk policies linked to this risk profile: one active, one inactive
      action_data = {
        'risk_assessment_sources' => {
          'risk_profile' => { 'enabled' => true, 'id' => risk_profile_id }
        }
      }
      account_id = workspace.account_id
      policy1 = FactoryBot.create(:risk_policy,
        name: 'Associated Risk Policy One',
        workspace_id: workspace.display_id,
        account_id: account_id,
        active: true,
        is_default: false,
        status: :published)
      policy1.policy_detail.update!(action_data: action_data)

      policy2 = FactoryBot.create(:risk_policy,
        name: 'Associated Risk Policy Two',
        workspace_id: workspace.display_id,
        account_id: account_id,
        active: false,
        is_default: false,
        status: :published)
      policy2.policy_detail.update!(action_data: action_data)

      draft_policy = FactoryBot.create(:risk_policy,
        name: 'Draft Associated Risk Policy',
        workspace_id: workspace.display_id,
        account_id: account_id,
        active: false,
        is_default: false,
        status: :draft)
      draft_policy.policy_detail.update!(action_data: action_data)

      get "#{api_path}/#{risk_profile_id}/fetch-associated-policies", headers: headers
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json).to have_key('policies')
      expect(json['meta']['total_entries']).to eq(2)
      # Published policies only: both active and inactive are included; draft status is excluded.
      expect(json['policies'].size).to eq(2)
      expect(json['policies'].map { |p| p['id'] }).to contain_exactly(policy1.id, policy2.id)
      expect(json['policies'].map { |p| p['id'] }).not_to include(draft_policy.id)

      json['policies'].each do |p|
        expect(p).to include('id', 'name', 'workspace_id', 'active', 'is_default', 'status')
        expect(p['workspace_id']).to eq(workspace.display_id)
        expect(p['status']).to eq('published')
      end

      by_id = json['policies'].index_by { |p| p['id'] }
      expect(by_id[policy1.id]['active']).to eq(true)
      expect(by_id[policy2.id]['active']).to eq(false)
    end
  end

  describe 'PUT /api/_/ws/:workspace_id/risk-profiles/:id' do
    it 'updates the risk profile name and description' do
      profile = workspace.change_risk_profiles.create!(valid_create_params.merge(workspace_id: workspace.display_id))
      full_update_payload = valid_create_params.merge(name: 'Updated Name', description: 'Updated Description')
      put "#{api_path}/#{profile.id}", params: { risk_profile: full_update_payload }.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['risk_profile']).to include('name' => 'Updated Name', 'description' => 'Updated Description', 'module_type' => 'change', 'status' => 'active')
      expect(json['risk_profile']['config']).to be_present
      expect(json['risk_profile']['score_conditions']).to be_present
    end

    it 'Verify that edits to a draft profile can be saved and published' do
      draft_payload = { name: "Draft to publish #{SecureRandom.hex(4)}", description: 'Initial draft description', module_type: 'change', status: 'draft',
                        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50 } },
                        score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 3, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'draft' }] }] } } } }
      post api_path, params: { risk_profile: draft_payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      draft_id = JSON.parse(response.body)['risk_profile']['id']

      publish_payload = valid_create_params.merge(name: draft_payload[:name], description: 'Published description with edits', status: 'active',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 60, 'status' => 40 } },
        score_conditions: { 'field_conditions' => {
          'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 8, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'published' }] }] },
          'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] }
        } })
      put "#{api_path}/#{draft_id}", params: { risk_profile: publish_payload }.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      published_profile = JSON.parse(response.body)['risk_profile']
      expect(published_profile['id']).to eq(draft_id)
      expect(published_profile).to include('status' => 'active', 'description' => 'Published description with edits')
    end

    it 'Verify adding new parameters to risk profile with manual weights' do
      create_payload = valid_create_params.merge(name: 'Risk profile updating with manual weights',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 100 } },
        score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] } } })
      post api_path, params: { risk_profile: create_payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      profile_id = json['risk_profile']['id']
      expect(json['risk_profile']['config']['weightage_distribution'].keys).to contain_exactly('subject')

      update_payload = valid_create_params.merge(name: create_payload[:name],
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 20, 'status' => 50, 'priority' => 30 } },
        score_conditions: { 'field_conditions' => {
          'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] },
          'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 9, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] },
          'priority' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'priority', 'operator' => 'equals', 'value' => 'high' }] }] }
        } })
      put "#{api_path}/#{profile_id}", params: { risk_profile: update_payload }.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      profile = JSON.parse(response.body)['risk_profile']
      expect(profile).to include(
        'config' => { 'type' => 1, 'weightage_distribution' => { 'subject' => 20, 'status' => 50, 'priority' => 30 } },
        'score_conditions' => { 'field_conditions' => {
          'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] },
          'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 9, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] },
          'priority' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'priority', 'operator' => 'equals', 'value' => 'high' }] }] }
        } }
      )
    end

    it 'Verify adding new parameters to risk profile with equal weights' do
      create_payload = valid_create_params.merge(name: "Equal weights add param #{SecureRandom.hex(4)}",
        config: { 'type' => 2, 'weightage_distribution' => { 'subject' => 1 } },
        score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] } } })
      post api_path, params: { risk_profile: create_payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      profile_id = json['risk_profile']['id']

      update_payload = valid_create_params.merge(name: create_payload[:name],
        config: { 'type' => 2, 'weightage_distribution' => { 'subject' => 1, 'status' => 1, 'priority' => 1 } },
        score_conditions: { 'field_conditions' => {
          'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] },
          'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] },
          'priority' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'priority', 'operator' => 'equals', 'value' => 'high' }] }] }
        } })
      put "#{api_path}/#{profile_id}", params: { risk_profile: update_payload }.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      profile = JSON.parse(response.body)['risk_profile']
      expect(profile).to include(
        'config' => { 'type' => 2, 'weightage_distribution' => { 'subject' => 1, 'status' => 1, 'priority' => 1 } },
        'score_conditions' => { 'field_conditions' => {
          'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] },
          'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] },
          'priority' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'priority', 'operator' => 'equals', 'value' => 'high' }] }] }
        } }
      )
    end

    it 'Verify removing parameters from risk profile with manual weights' do
      create_payload = valid_create_params.merge(name: "Manual weights remove param #{SecureRandom.hex(4)}",
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 20, 'status' => 50, 'priority' => 30 } },
        score_conditions: { 'field_conditions' => {
          'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] },
          'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 9, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] },
          'priority' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'priority', 'operator' => 'equals', 'value' => 'high' }] }] }
        } })
      post api_path, params: { risk_profile: create_payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      profile_id = json['risk_profile']['id']
      expect(json['risk_profile']['config']['weightage_distribution'].keys).to contain_exactly('subject', 'status', 'priority')

      update_payload = valid_create_params.merge(name: create_payload[:name],
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 100 } },
        score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] } } })
      put "#{api_path}/#{profile_id}", params: { risk_profile: update_payload }.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      profile = JSON.parse(response.body)['risk_profile']
      expect(profile).to include(
        'config' => { 'type' => 1, 'weightage_distribution' => { 'subject' => 100 } },
        'score_conditions' => { 'field_conditions' => {
          'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] }
        } }
      )
    end

    it 'Verify removing parameters from risk profile with equal weights' do
      create_payload = valid_create_params.merge(name: "Equal weights remove param #{SecureRandom.hex(4)}",
        config: { 'type' => 2, 'weightage_distribution' => { 'subject' => 1, 'status' => 1, 'priority' => 1 } },
        score_conditions: { 'field_conditions' => {
          'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] },
          'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] },
          'priority' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'priority', 'operator' => 'equals', 'value' => 'high' }] }] }
        } })
      post api_path, params: { risk_profile: create_payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      profile_id = json['risk_profile']['id']

      update_payload = valid_create_params.merge(name: create_payload[:name],
        config: { 'type' => 2, 'weightage_distribution' => { 'subject' => 1 } },
        score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] } } })
      put "#{api_path}/#{profile_id}", params: { risk_profile: update_payload }.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      profile = JSON.parse(response.body)['risk_profile']
      expect(profile).to include(
        'config' => { 'type' => 2, 'weightage_distribution' => { 'subject' => 1 } },
        'score_conditions' => { 'field_conditions' => {
          'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] }
        } }
      )
    end

    it 'Verify that edits to a draft profile can be saved as a draft' do
      draft_payload = { name: "Editable draft #{SecureRandom.hex(4)}", description: 'Original draft description', module_type: 'change', status: 'draft',
                        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50 } },
                        score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 3, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'initial' }] }] } } } }
      post api_path, params: { risk_profile: draft_payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      draft_id = JSON.parse(response.body)['risk_profile']['id']

      update_payload = { name: draft_payload[:name], description: 'Updated draft description', module_type: 'change', status: 'draft',
                         config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 60, 'status' => 40 } },
                         score_conditions: { 'field_conditions' => {
                           'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 8, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'edited' }] }] },
                           'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] }
                         } } }
      put "#{api_path}/#{draft_id}", params: { risk_profile: update_payload }.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      updated_profile = JSON.parse(response.body)['risk_profile']
      expect(updated_profile['id']).to eq(draft_id)
      expect(updated_profile).to include('status' => 'draft', 'description' => 'Updated draft description')
    end

    it 'Verify error when updating a profile that does not exist' do
      update_payload = valid_create_params.merge(name: 'Ghost Profile', description: 'Does not exist')
      put "#{api_path}/999999", params: { risk_profile: update_payload }.to_json, headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'Verify error response when update fails at model level' do
      profile = workspace.change_risk_profiles.create!(valid_create_params.merge(name: "Update fail #{SecureRandom.hex(4)}", workspace_id: workspace.display_id))
      allow_any_instance_of(RiskProfiles::RiskProfile).to receive(:update).and_return(false)

      update_payload = valid_create_params.merge(name: profile.name, description: 'Should fail')
      put "#{api_path}/#{profile.id}", params: { risk_profile: update_payload }.to_json, headers: headers
      expect(response).not_to have_http_status(:ok)

      get "#{api_path}/#{profile.id}", headers: headers
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['risk_profile']['description']).not_to eq('Should fail')
    end

    it 'Verify update fails when name conflicts with an existing profile (delegator validation)' do
      first_profile = workspace.change_risk_profiles.create!(valid_create_params.merge(name: "Existing profile #{SecureRandom.hex(4)}", workspace_id: workspace.display_id))
      second_profile = workspace.change_risk_profiles.create!(valid_create_params.merge(name: "Second profile #{SecureRandom.hex(4)}", workspace_id: workspace.display_id))

      update_payload = valid_create_params.merge(name: first_profile.name)
      put "#{api_path}/#{second_profile.id}", params: { risk_profile: update_payload }.to_json, headers: headers
      expect(response.code).to eq('400')
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('name')

      get "#{api_path}/#{second_profile.id}", headers: headers
      json = JSON.parse(response.body)
      expect(json['risk_profile']['name']).to eq(second_profile.name)
    end

    it 'Verify update returns error when update service fails' do
      profile = workspace.change_risk_profiles.create!(valid_create_params.merge(
        name: "Service fail profile #{SecureRandom.hex(4)}", workspace_id: workspace.display_id
      ))

      allow_any_instance_of(RiskProfiles::RiskProfile).to receive(:update).and_return(false)

      update_payload = valid_create_params.merge(name: profile.name, description: 'Should not persist')
      put "#{api_path}/#{profile.id}", params: { risk_profile: update_payload }.to_json, headers: headers
      expect(response).not_to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json).to have_key('message')
      expect(json['message']).to include('something went wrong')
    end
  end

  describe 'PUT /api/_/ws/:workspace_id/risk-profiles/:id/activate-profile' do
    it 'updates an active risk profile when changes are sent via activate-profile' do
      post api_path, params: { risk_profile: valid_create_params.merge(name: "Active for activate #{SecureRandom.hex(4)}") }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      profile_id = JSON.parse(response.body)['risk_profile']['id']

      activate_payload = valid_create_params.merge(
        name: 'Updated via activate-profile',
        description: 'Description after activate-profile',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 60, 'status' => 40 } },
        score_conditions: { 'field_conditions' => {
          'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 8, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'activate' }] }] },
          'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 9, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] }
        } }
      )
      put activate_profile_path(profile_id), params: { risk_profile: activate_payload }.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)['risk_profile']
      expect(json['id']).to eq(profile_id)
      expect(json).to include(
        'name' => 'Updated via activate-profile',
        'description' => 'Description after activate-profile',
        'status' => 'active'
      )
      expect(json['config']).to eq({ 'type' => 1, 'weightage_distribution' => { 'subject' => 60, 'status' => 40 } })

      persisted = workspace.change_risk_profiles.find(profile_id)
      expect(persisted.name).to eq('Updated via activate-profile')
      expect(persisted.description).to eq('Description after activate-profile')
    end

    it 'promotes draft to parent when a draft exists for an active profile, deletes the draft, and returns the parent' do
      parent_payload = valid_create_params.merge(name: "Parent for activate #{SecureRandom.hex(4)}", status: 'active',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50, 'status' => 50 } },
        score_conditions: { 'field_conditions' => {
          'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'old' }] }] },
          'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 3, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] }
        } })
      post api_path, params: { risk_profile: parent_payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      parent_id = JSON.parse(response.body)['risk_profile']['id']

      draft_payload = valid_create_params.merge(name: "#{parent_payload[:name]} draft",
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 70, 'status' => 30 } },
        score_conditions: { 'field_conditions' => {
          'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 9, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'updated' }] }] },
          'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 7, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'closed' }] }] }
        } })
      put save_draft_path(parent_id), params: { risk_profile: draft_payload }.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      draft_id = JSON.parse(response.body)['risk_profile']['id']

      put activate_profile_path(draft_id), params: { risk_profile: draft_payload }.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)['risk_profile']

      expect(result['id']).to eq(parent_id)
      expect(result).to include('status' => 'active',
        'config' => { 'type' => 1, 'weightage_distribution' => { 'subject' => 70, 'status' => 30 } })

      get "#{api_path}/#{parent_id}", headers: headers
      expect(response).to have_http_status(:ok)

      get "#{api_path}/#{draft_id}", headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'promotes a standalone draft to active (same id) when activate-profile is called with a full active payload' do
      draft_payload = {
        name: "Standalone draft #{SecureRandom.hex(4)}",
        description: 'Draft before activation',
        module_type: 'change',
        status: 'draft',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50 } },
        score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 3, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'draft' }] }] } } }
      }
      post api_path, params: { risk_profile: draft_payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      draft_id = JSON.parse(response.body)['risk_profile']['id']

      activate_payload = valid_create_params.merge(
        name: draft_payload[:name],
        description: 'Published description via activate-profile',
        status: 'draft',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 60, 'status' => 40 } },
        score_conditions: { 'field_conditions' => {
          'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 8, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'published' }] }] },
          'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] }
        } }
      )
      put activate_profile_path(draft_id), params: { risk_profile: activate_payload }.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      published = JSON.parse(response.body)['risk_profile']

      expect(published['id']).to eq(draft_id)
      expect(published).to include('status' => 'active', 'description' => 'Published description via activate-profile')

      expect(workspace.change_risk_profiles.exists?(id: draft_id)).to be(true)
    end

    it 'returns not found when activate-profile is called for an unknown id' do
      put activate_profile_path(999_999), params: { risk_profile: valid_create_params }.to_json, headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'returns validation errors when activate-profile payload fails RiskProfileValidation' do
      profile = workspace.change_risk_profiles.create!(valid_create_params.merge(
        name: "Profile for bad activate #{SecureRandom.hex(4)}", workspace_id: workspace.display_id
      ))
      bad_payload = valid_create_params.merge(
        name: profile.name,
        status: 'active',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 40, 'status' => 50 } }
      )
      put activate_profile_path(profile.id), params: { risk_profile: bad_payload }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
    end

    it 'returns error when activate-profile would violate name uniqueness' do
      first_profile = workspace.change_risk_profiles.create!(valid_create_params.merge(name: "Existing for activate #{SecureRandom.hex(4)}", workspace_id: workspace.display_id))
      second_profile = workspace.change_risk_profiles.create!(valid_create_params.merge(name: "Second for activate #{SecureRandom.hex(4)}", workspace_id: workspace.display_id))

      activate_payload = valid_create_params.merge(name: first_profile.name)
      put activate_profile_path(second_profile.id), params: { risk_profile: activate_payload }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('name')
      expect(json['errors'][0]['message']).to include(duplicate_risk_profile_name_message(first_profile.name))
    end

    it 'returns error when activate-profile promotes draft to parent but draft destroy fails' do
      parent = workspace.change_risk_profiles.create!(valid_create_params.merge(
        name: "Parent activate destroy fail #{SecureRandom.hex(4)}", workspace_id: workspace.display_id
      ))
      draft = workspace.change_risk_profiles.create!(valid_create_params.merge(
        name: "Draft activate destroy fail #{SecureRandom.hex(4)}", status: 'draft', published_risk_profile_id: parent.id, workspace_id: workspace.display_id,
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 100 } },
        score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] } } }
      ))

      allow_any_instance_of(RiskProfiles::RiskProfile).to receive(:destroy).and_return(false)

      activate_payload = valid_create_params.merge(name: draft.name, status: 'active')
      put activate_profile_path(draft.id), params: { risk_profile: activate_payload }.to_json, headers: headers
      expect(response).not_to have_http_status(:ok)

      get "#{api_path}/#{draft.id}", headers: headers
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['risk_profile']['status']).to eq('draft')
    end

    it 'returns error when activate-profile update fails at model level for an active profile' do
      profile = workspace.change_risk_profiles.create!(valid_create_params.merge(
        name: "Active model fail #{SecureRandom.hex(4)}", workspace_id: workspace.display_id
      ))
      allow_any_instance_of(RiskProfiles::RiskProfile).to receive(:update).and_return(false)

      activate_payload = valid_create_params.merge(name: profile.name, description: 'Should not persist')
      put activate_profile_path(profile.id), params: { risk_profile: activate_payload }.to_json, headers: headers
      expect(response).not_to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json).to have_key('message')

      get "#{api_path}/#{profile.id}", headers: headers
      expect(JSON.parse(response.body)['risk_profile']['description']).not_to eq('Should not persist')
    end
  end

  describe 'PUT /api/_/ws/:workspace_id/risk-profiles/:id/save-draft' do
    it 'updates an existing standalone draft when save-draft is called on that draft' do
      draft_payload = {
        name: "Standalone draft save #{SecureRandom.hex(4)}",
        description: 'Initial draft',
        module_type: 'change',
        status: 'draft',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50 } },
        score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 3, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] } } }
      }
      post api_path, params: { risk_profile: draft_payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      draft_id = JSON.parse(response.body)['risk_profile']['id']

      save_payload = draft_payload.merge(
        description: 'Updated via save-draft',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 60, 'status' => 40 } },
        score_conditions: { 'field_conditions' => {
          'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 7, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'saved' }] }] },
          'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] }
        } }
      )
      put save_draft_path(draft_id), params: { risk_profile: save_payload }.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)['risk_profile']
      expect(json['id']).to eq(draft_id)
      expect(json['status']).to eq('draft')
      expect(json['description']).to eq('Updated via save-draft')

      persisted = workspace.change_risk_profiles.find(draft_id)
      expect(persisted.description).to eq('Updated via save-draft')
    end

    it 'creates a new draft for an active profile when save-draft is called and no draft exists yet' do
      parent_payload = valid_create_params.merge(name: "Active for save-draft #{SecureRandom.hex(4)}", status: 'active')
      post api_path, params: { risk_profile: parent_payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      parent_id = JSON.parse(response.body)['risk_profile']['id']

      draft_save_payload = {
        name: "#{parent_payload[:name]} draft",
        description: 'Draft created via save-draft on active parent',
        module_type: 'change',
        status: 'active',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50 } },
        score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 4, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'new' }] }] } } }
      }
      put save_draft_path(parent_id), params: { risk_profile: draft_save_payload }.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)['risk_profile']

      expect(json['id']).not_to eq(parent_id)
      expect(json['status']).to eq('draft')
      expect(json['published_risk_profile_id']).to eq(parent_id)
      expect(json['description']).to eq('Draft created via save-draft on active parent')

      expect(workspace.change_risk_profiles.where(published_risk_profile_id: parent_id, status: :draft).count).to eq(1)
    end

    it 'updates the existing child draft when save-draft is called on the active parent' do
      parent_payload = valid_create_params.merge(name: "Parent with child draft #{SecureRandom.hex(4)}", status: 'active')
      post api_path, params: { risk_profile: parent_payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      parent_id = JSON.parse(response.body)['risk_profile']['id']

      initial_draft_name = "#{parent_payload[:name]} draft v1"
      first_save_payload = {
        name: initial_draft_name,
        description: 'Child draft before parent save-draft',
        module_type: 'change',
        status: 'active',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 100 } },
        score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'v1' }] }] } } }
      }
      put save_draft_path(parent_id), params: { risk_profile: first_save_payload }.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      draft_id = JSON.parse(response.body)['risk_profile']['id']

      save_payload = valid_create_params.merge(
        name: initial_draft_name,
        status: 'draft',
        description: 'Child draft updated via save-draft on parent',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50, 'status' => 50 } },
        score_conditions: { 'field_conditions' => {
          'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 8, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'v2' }] }] },
          'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 6, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] }
        } }
      )
      put save_draft_path(parent_id), params: { risk_profile: save_payload }.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)['risk_profile']

      expect(json['id']).to eq(draft_id)
      expect(json['published_risk_profile_id']).to eq(parent_id)
      expect(json['status']).to eq('draft')
      expect(json['description']).to eq('Child draft updated via save-draft on parent')

      expect(workspace.change_risk_profiles.where(published_risk_profile_id: parent_id, status: :draft).count).to eq(1)
    end

    it 'returns not found when save-draft is called for an unknown id' do
      put save_draft_path(999_999), params: { risk_profile: valid_create_params.merge(status: 'draft') }.to_json, headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'returns validation errors when save-draft payload has invalid status (field validators still run; structural validators do not)' do
      draft_payload = {
        name: "Draft for bad validation #{SecureRandom.hex(4)}",
        module_type: 'change',
        status: 'draft',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50 } },
        score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 3, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] } } }
      }
      post api_path, params: { risk_profile: draft_payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      draft_id = JSON.parse(response.body)['risk_profile']['id']

      bad_payload = valid_create_params.merge(
        name: draft_payload[:name],
        status: 'invalid_status',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 40, 'status' => 50 } }
      )
      put save_draft_path(draft_id), params: { risk_profile: bad_payload }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
    end

    it 'allows save-draft when manual weights do not sum to 100 (structural validators are not run for save-draft)' do
      draft_payload = {
        name: "Draft save structural off #{SecureRandom.hex(4)}",
        module_type: 'change',
        status: 'draft',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50 } },
        score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 3, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] } } }
      }
      post api_path, params: { risk_profile: draft_payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      draft_id = JSON.parse(response.body)['risk_profile']['id']

      save_payload = valid_create_params.merge(
        name: draft_payload[:name],
        status: 'draft',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 30, 'status' => 40 } },
        score_conditions: { 'field_conditions' => {} }
      )
      put save_draft_path(draft_id), params: { risk_profile: save_payload }.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['risk_profile']['id']).to eq(draft_id)
    end

    it 'returns error when save-draft would violate name uniqueness' do
      first_profile = workspace.change_risk_profiles.create!(valid_create_params.merge(name: "Existing for save-draft #{SecureRandom.hex(4)}", workspace_id: workspace.display_id))
      second_profile = workspace.change_risk_profiles.create!(valid_create_params.merge(name: "Second for save-draft #{SecureRandom.hex(4)}", workspace_id: workspace.display_id))

      save_payload = valid_create_params.merge(name: first_profile.name, status: 'active')
      put save_draft_path(second_profile.id), params: { risk_profile: save_payload }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('name')
      expect(json['errors'][0]['message']).to include(duplicate_risk_profile_name_message(first_profile.name))
    end

    it 'returns error when save-draft update fails at model level' do
      draft_payload = {
        name: "Draft model fail #{SecureRandom.hex(4)}",
        module_type: 'change',
        status: 'draft',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50 } },
        score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 3, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] } } }
      }
      post api_path, params: { risk_profile: draft_payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      draft_id = JSON.parse(response.body)['risk_profile']['id']

      allow_any_instance_of(RiskProfiles::RiskProfile).to receive(:update).and_return(false)

      update_payload = draft_payload.merge(description: 'Should not persist')
      put save_draft_path(draft_id), params: { risk_profile: update_payload }.to_json, headers: headers
      expect(response).not_to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json).to have_key('message')

      get "#{api_path}/#{draft_id}", headers: headers
      expect(JSON.parse(response.body)['risk_profile']['description']).not_to eq('Should not persist')
    end
  end

  describe 'GET /api/_/ws/:workspace_id/risk-profiles (index)' do
    before do
      base_params = { workspace_id: workspace.display_id,
                      config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 100 } },
                      score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] } } } }

      @active_one = workspace.change_risk_profiles.create!(base_params.merge(name: 'risk_profile_active_1', status: 'active', description: 'First active'))
      @active_two = workspace.change_risk_profiles.create!(base_params.merge(name: 'risk_profile_active_2', status: 'active', description: 'Second active'))
      @active_three = workspace.change_risk_profiles.create!(base_params.merge(name: 'risk_profile_active_3', status: 'active', description: 'Third active'))
      @draft_one = workspace.change_risk_profiles.create!(base_params.merge(name: 'risk_profile_draft_1', status: 'draft', description: 'First draft'))
      @draft_two = workspace.change_risk_profiles.create!(base_params.merge(name: 'risk_profile_draft_2', status: 'draft', description: 'Second draft'))

      base_time = Time.current
      @active_one.update_columns(created_at: base_time - 5.minutes, updated_at: base_time - 3.minutes)
      @active_two.update_columns(created_at: base_time - 4.minutes, updated_at: base_time - 1.minute)
      @active_three.update_columns(created_at: base_time - 3.minutes, updated_at: base_time - 5.minutes)
      @draft_one.update_columns(created_at: base_time - 2.minutes, updated_at: base_time - 4.minutes)
      @draft_two.update_columns(created_at: base_time - 1.minute, updated_at: base_time - 2.minutes)
    end

    it 'Verify admin can view a list of all saved profiles (active and draft)' do
      get api_path, headers: headers
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      profiles = json['risk_profiles']
      expect(profiles.length).to eq(5)
      statuses = profiles.map { |p| p['status'] }.uniq.sort
      expect(statuses).to eq(%w[active draft])
      names = profiles.map { |p| p['name'] }
      expect(names).to include('risk_profile_active_1', 'risk_profile_active_2', 'risk_profile_active_3', 'risk_profile_draft_1', 'risk_profile_draft_2')
    end

    it 'returns only active risk profiles when active is true' do
      get api_path, params: { active: 'true' }, headers: headers
      expect(response).to have_http_status(:ok)
      profiles = JSON.parse(response.body)['risk_profiles']
      expect(profiles.length).to eq(3)
      expect(profiles.map { |p| p['status'] }.uniq).to eq(['active'])
      expect(profiles.map { |p| p['name'] }).to contain_exactly(
        'risk_profile_active_1', 'risk_profile_active_2', 'risk_profile_active_3'
      )
    end

    it 'returns profiles sorted by created_at ascending when order_type is asc' do
      get api_path, headers: headers
      expect(response).to have_http_status(:ok)
      profiles = JSON.parse(response.body)['risk_profiles']
      expect(profiles.map { |p| p['id'] }).to eq(
        [@active_one.id, @active_two.id, @active_three.id, @draft_one.id, @draft_two.id]
      )
    end

    it 'Verify admin can search profiles by name using search_term' do
      get api_path, params: { search_term: 'draft' }, headers: headers
      expect(response).to have_http_status(:ok)
      profiles = JSON.parse(response.body)['risk_profiles']
      expect(profiles.length).to eq(2)
      expect(profiles.map { |p| p['name'] }).to match_array(%w[risk_profile_draft_1 risk_profile_draft_2])

      get api_path, params: { search_term: 'active_1' }, headers: headers
      expect(response).to have_http_status(:ok)
      profiles = JSON.parse(response.body)['risk_profiles']
      expect(profiles.length).to eq(1)
      expect(profiles.first['name']).to eq('risk_profile_active_1')

      get api_path, params: { search_term: 'nonexistent' }, headers: headers
      expect(response).to have_http_status(:ok)
      profiles = JSON.parse(response.body)['risk_profiles']
      expect(profiles.length).to eq(0)
    end

    it 'returns parent with nested draft when active parent and child draft use different names and search matches draft name' do
      active_name = "Active parent for draft search #{SecureRandom.hex(4)}"
      draft_name = "Draft only name for search #{SecureRandom.hex(4)}"

      post api_path, params: { risk_profile: valid_create_params.merge(name: active_name) }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      active_id = JSON.parse(response.body)['risk_profile']['id']

      put save_draft_path(active_id), params: { risk_profile: valid_create_params.merge(
        name: draft_name,
        description: 'Child draft for search',
        status: 'active',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50 } },
        score_conditions: {
          'field_conditions' => {
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }
              ]
            }
          }
        }
      ) }.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      draft_id = JSON.parse(response.body)['risk_profile']['id']

      get api_path, params: { search_term: draft_name }, headers: headers
      expect(response).to have_http_status(:ok)
      profiles = JSON.parse(response.body)['risk_profiles']
      matching = profiles.select { |p| p['id'] == active_id }
      expect(matching.size).to eq(1)
      entry = matching.first
      expect(entry['name']).to eq(active_name)
      expect(entry['status']).to eq('active')
      expect(entry['draft_risk_profile']).to be_present
      expect(entry['draft_risk_profile']['id']).to eq(draft_id)
      expect(entry['draft_risk_profile']['name']).to eq(draft_name)
      expect(entry['draft_risk_profile']['status']).to eq('draft')
    end

    it 'Verify draft profile with parent is not listed individually and appears under draft_risk_profile of parent' do
      parent = workspace.change_risk_profiles.create!(name: "Parent for draft listing #{SecureRandom.hex(4)}", module_type: 'change', status: 'active', workspace_id: workspace.display_id,
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 100 } },
        score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] } } })

      draft = workspace.change_risk_profiles.create!(name: "Draft of parent #{SecureRandom.hex(4)}", module_type: 'change', status: 'draft', published_risk_profile_id: parent.id, workspace_id: workspace.display_id,
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 80 } },
        score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'draft' }] }] } } })

      get api_path, headers: headers
      expect(response).to have_http_status(:ok)
      profiles = JSON.parse(response.body)['risk_profiles']

      listed_ids = profiles.map { |p| p['id'] }
      expect(listed_ids).to include(parent.id)
      expect(listed_ids).not_to include(draft.id)

      parent_entry = profiles.find { |p| p['id'] == parent.id }
      expect(parent_entry).to have_key('draft_risk_profile')
      expect(parent_entry['draft_risk_profile']).to be_present
      expect(parent_entry['draft_risk_profile']['id']).to eq(draft.id)
      expect(parent_entry['draft_risk_profile']['name']).to eq(draft.name)
      expect(parent_entry['draft_risk_profile']['status']).to eq('draft')
    end

    it 'Verify associated_policy_count is returned correctly for risk profiles' do
      profile_one = workspace.change_risk_profiles.create!(valid_create_params.merge(
        name: "Profile with 2 policies #{SecureRandom.hex(4)}", workspace_id: workspace.display_id
      ))
      profile_two = workspace.change_risk_profiles.create!(valid_create_params.merge(
        name: "Profile with 1 policy #{SecureRandom.hex(4)}", workspace_id: workspace.display_id
      ))
      profile_three = workspace.change_risk_profiles.create!(valid_create_params.merge(
        name: "Profile with 0 policies #{SecureRandom.hex(4)}", workspace_id: workspace.display_id
      ))

      action_data_for = lambda do |risk_profile_id, enabled|
        {
          'weightable_distribution' => 2,
          'risk_assessment_sources' => {
            'risk_profile' => { 'enabled' => enabled, 'id' => risk_profile_id, 'weight' => 1 },
            'survey' => { 'enabled' => false, 'id' => nil, 'weight' => 1 }
          }
        }
      end

      policy_params = lambda do |name|
        {
          name: name, module_type: :change, policy_type: :risk_policy, status: :published,
          workspace_id: workspace.display_id, active: true, position: 1
        }
      end

      policy_one = Policy::Change::RiskPolicy.create!(policy_params.call("Policy A1 #{SecureRandom.hex(4)}"))
      policy_one.policy_detail.update!(action_data: action_data_for.call(profile_one.id, true))

      policy_two = Policy::Change::RiskPolicy.create!(policy_params.call("Policy A2 #{SecureRandom.hex(4)}"))
      policy_two.policy_detail.update!(action_data: action_data_for.call(profile_one.id, true))

      policy_three = Policy::Change::RiskPolicy.create!(policy_params.call("Policy B1 #{SecureRandom.hex(4)}"))
      policy_three.policy_detail.update!(action_data: action_data_for.call(profile_two.id, true))

      policy_four = Policy::Change::RiskPolicy.create!(policy_params.call("Policy C1 #{SecureRandom.hex(4)}"))
      policy_four.policy_detail.update!(action_data: action_data_for.call(profile_three.id, false))

      get api_path, headers: headers
      expect(response).to have_http_status(:ok)
      profiles = JSON.parse(response.body)['risk_profiles']

      profile_one_resp = profiles.find { |p| p['id'] == profile_one.id }
      profile_two_resp = profiles.find { |p| p['id'] == profile_two.id }
      profile_three_resp = profiles.find { |p| p['id'] == profile_three.id }

      expect(profile_one_resp['associated_policy_count']).to eq(2)
      expect(profile_two_resp['associated_policy_count']).to eq(1)
      expect(profile_three_resp['associated_policy_count']).to eq(0)
    end
  end

  describe 'DELETE /api/_/ws/:workspace_id/risk-profiles/:id' do
    it 'returns 400 when the risk profile is linked to a published risk policy' do
      profile = workspace.change_risk_profiles.create!(valid_create_params.merge(
        name: "Profile linked to policy #{SecureRandom.hex(4)}", workspace_id: workspace.display_id
      ))
      action_data = {
        'risk_assessment_sources' => {
          'risk_profile' => { 'enabled' => true, 'id' => profile.id }
        }
      }
      policy = Policy::Change::RiskPolicy.create!(
        name: "Policy blocks delete #{SecureRandom.hex(4)}",
        module_type: :change,
        policy_type: :risk_policy,
        status: :published,
        workspace_id: workspace.display_id,
        active: true,
        position: 1
      )
      policy.policy_detail.update!(action_data: action_data)

      delete "#{api_path}/#{profile.id}", headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      messages = json['errors'].map { |e| e['message'] }.join
      expect(messages).to include('Risk policies must be unlinked to delete the risk profile')
      expect(workspace.change_risk_profiles.exists?(id: profile.id)).to be(true)
    end

    it 'deletes the risk profile when associated published policy count is zero (FetchAssociatedPoliciesService)' do
      profile = workspace.change_risk_profiles.create!(valid_create_params.merge(
        name: "Profile with no linked policies #{SecureRandom.hex(4)}", workspace_id: workspace.display_id
      ))
      risk_profile_id = profile.id
      policies_by_profile = Policy::Policies::FetchAssociatedPoliciesService.new(
        policy_attribute: 'action_data',
        risk_profile_ids: [risk_profile_id],
        only_count_flag: true
      ).call
      expect(policies_by_profile.dig(risk_profile_id, :count) || 0).to eq(0)

      delete "#{api_path}/#{profile.id}", headers: headers
      expect(response).to have_http_status(:ok)
      expect(workspace.change_risk_profiles.find_by(id: profile.id)).to be_nil
    end

    it 'Verify deleting the risk profile' do
      profile = workspace.change_risk_profiles.create!(valid_create_params.merge(workspace_id: workspace.display_id))
      delete "#{api_path}/#{profile.id}", headers: headers
      expect(response).to have_http_status(:ok)

      get "#{api_path}/#{profile.id}", headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'Verify deleting an unavailable profile returns not found' do
      delete "#{api_path}/999999", headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'Verify error response when destroy fails' do
      profile = workspace.change_risk_profiles.create!(valid_create_params.merge(workspace_id: workspace.display_id))
      allow_any_instance_of(RiskProfiles::RiskProfile).to receive(:destroy).and_return(false)

      delete "#{api_path}/#{profile.id}", headers: headers
      expect(response).not_to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json).to have_key('message')
      expect(json['message']).to include('something went wrong')

      get "#{api_path}/#{profile.id}", headers: headers
      expect(response).to have_http_status(:ok)
    end
  end

  describe 'name uniqueness (activate-profile and save-draft)' do
    def activate_body(name)
      valid_create_params.merge(
        name: name,
        description: 'activate body',
        status: 'active',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50, 'status' => 50 } },
        score_conditions: valid_create_params[:score_conditions]
      )
    end

    def draft_body(name)
      {
        name: name,
        description: 'draft body',
        module_type: 'change',
        status: 'draft',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50 } },
        score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 3, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] } } }
      }
    end

    def expect_name_error(conflicting_name:)
      expect(response).to have_http_status(:bad_request)
      expected_message = duplicate_risk_profile_name_message(conflicting_name)
      errors = JSON.parse(response.body)['errors'] || []
      expect(errors).to be_present
      expect(errors.any? { |error| error['field'].include?('name') }).to be(true)
      expect(errors.any? { |error| error['message'].include?(expected_message) }).to be(true)
    end

    def child_save_draft_body(name)
      draft_body(name).merge(
        description: 'via parent save-draft',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50, 'status' => 50 } },
        score_conditions: valid_create_params[:score_conditions]
      )
    end

    describe 'activate-profile — updating an active risk profile' do
      before do
        @hex = SecureRandom.hex(4)
        @active_target = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "active_target_#{@hex}", workspace_id: workspace.display_id)
        )
        @other_active = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "other_active_#{@hex}", workspace_id: workspace.display_id)
        )
        @standalone_draft = workspace.change_risk_profiles.create!(
          draft_body("standalone_draft_#{@hex}").merge(workspace_id: workspace.display_id)
        )
        @parent_other = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "parent_other_#{@hex}", workspace_id: workspace.display_id)
        )
        @child_of_other_parent = workspace.change_risk_profiles.create!(
          draft_body("child_of_other_#{@hex}").merge(published_risk_profile_id: @parent_other.id, workspace_id: workspace.display_id)
        )
      end

      it 'succeeds when the name is unchanged' do
        put activate_profile_path(@active_target.id), params: { risk_profile: activate_body(@active_target.name) }.to_json, headers: headers
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['risk_profile']['name']).to eq(@active_target.name)
      end

      it 'succeeds when the new name matches its own child draft' do
        hex = SecureRandom.hex(4)
        active_with_child = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "active_with_child_#{hex}", workspace_id: workspace.display_id)
        )
        child = workspace.change_risk_profiles.create!(
          draft_body("child_of_active_#{hex}").merge(published_risk_profile_id: active_with_child.id, workspace_id: workspace.display_id)
        )
        put activate_profile_path(active_with_child.id), params: { risk_profile: activate_body(child.name) }.to_json, headers: headers
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['risk_profile']['name']).to eq(child.name)
      end

      it 'returns name error when the name matches another active profile' do
        put activate_profile_path(@active_target.id), params: { risk_profile: activate_body(@other_active.name) }.to_json, headers: headers
        expect_name_error(conflicting_name: @other_active.name)
      end

      it 'returns name error when the name matches a standalone draft' do
        put activate_profile_path(@active_target.id), params: { risk_profile: activate_body(@standalone_draft.name) }.to_json, headers: headers
        expect_name_error(conflicting_name: @standalone_draft.name)
      end

      it 'returns name error when the name matches a draft that belongs to another active profile' do
        put activate_profile_path(@active_target.id), params: { risk_profile: activate_body(@child_of_other_parent.name) }.to_json, headers: headers
        expect_name_error(conflicting_name: @child_of_other_parent.name)
      end
    end

    describe 'activate-profile — promote_draft_to_parent' do
      it 'succeeds when the promoted name matches the parent (draft shares parent name)' do
        hex = SecureRandom.hex(4)
        parent = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "promote_parent_#{hex}", workspace_id: workspace.display_id)
        )
        draft = workspace.change_risk_profiles.create!(
          draft_body(parent.name).merge(published_risk_profile_id: parent.id, workspace_id: workspace.display_id)
        )
        put activate_profile_path(draft.id), params: { risk_profile: activate_body(parent.name) }.to_json, headers: headers
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['risk_profile']['id']).to eq(parent.id)
        expect(JSON.parse(response.body)['risk_profile']['name']).to eq(parent.name)
      end

      it 'returns name error when the promoted name matches another active profile' do
        hex = SecureRandom.hex(4)
        parent = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "promote_parent_#{hex}", workspace_id: workspace.display_id)
        )
        draft = workspace.change_risk_profiles.create!(
          draft_body("promote_draft_work_#{hex}").merge(published_risk_profile_id: parent.id, workspace_id: workspace.display_id)
        )
        other_active = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "promote_other_active_#{hex}", workspace_id: workspace.display_id)
        )
        put activate_profile_path(draft.id), params: { risk_profile: activate_body(other_active.name) }.to_json, headers: headers
        expect_name_error(conflicting_name: other_active.name)
      end

      it 'returns name error when the promoted name matches a standalone draft' do
        hex = SecureRandom.hex(4)
        parent = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "promote_parent_#{hex}", workspace_id: workspace.display_id)
        )
        draft = workspace.change_risk_profiles.create!(
          draft_body("promote_draft_work_#{hex}").merge(published_risk_profile_id: parent.id, workspace_id: workspace.display_id)
        )
        standalone_draft = workspace.change_risk_profiles.create!(
          draft_body("promote_standalone_#{hex}").merge(workspace_id: workspace.display_id)
        )
        put activate_profile_path(draft.id), params: { risk_profile: activate_body(standalone_draft.name) }.to_json, headers: headers
        expect_name_error(conflicting_name: standalone_draft.name)
      end

      it 'returns name error when the promoted name matches a draft that belongs to another active profile' do
        hex = SecureRandom.hex(4)
        parent = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "promote_parent_#{hex}", workspace_id: workspace.display_id)
        )
        draft = workspace.change_risk_profiles.create!(
          draft_body("promote_draft_work_#{hex}").merge(published_risk_profile_id: parent.id, workspace_id: workspace.display_id)
        )
        parent_other = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "promote_parent_other_#{hex}", workspace_id: workspace.display_id)
        )
        child_of_other_parent = workspace.change_risk_profiles.create!(
          draft_body("promote_child_other_#{hex}").merge(published_risk_profile_id: parent_other.id, workspace_id: workspace.display_id)
        )
        put activate_profile_path(draft.id), params: { risk_profile: activate_body(child_of_other_parent.name) }.to_json, headers: headers
        expect_name_error(conflicting_name: child_of_other_parent.name)
      end

      it 'rolls back when parent update fails: draft is not destroyed and parent is unchanged' do
        hex = SecureRandom.hex(4)
        parent = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "rollback_parent_#{hex}", workspace_id: workspace.display_id)
        )
        draft = workspace.change_risk_profiles.create!(
          draft_body("rollback_draft_#{hex}").merge(published_risk_profile_id: parent.id, workspace_id: workspace.display_id)
        )
        other_active = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "rollback_other_active_#{hex}", workspace_id: workspace.display_id)
        )
        parent_name_before = parent.name

        put activate_profile_path(draft.id), params: { risk_profile: activate_body(other_active.name) }.to_json, headers: headers
        expect_name_error(conflicting_name: other_active.name)

        expect(workspace.change_risk_profiles.exists?(id: draft.id)).to be(true)
        expect(parent.reload.name).to eq(parent_name_before)
      end

      it 'rolls back parent update when draft destroy fails after a successful update in the transaction' do
        hex = SecureRandom.hex(4)
        parent = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "rollback_destroy_parent_#{hex}", workspace_id: workspace.display_id)
        )
        draft = workspace.change_risk_profiles.create!(
          draft_body(parent.name).merge(published_risk_profile_id: parent.id, workspace_id: workspace.display_id)
        )
        draft_id = draft.id
        parent_description_before = parent.description

        allow(RiskProfiles::RiskProfiles::DestroyService).to receive(:new).and_wrap_original do |method, **kwargs|
          service = method.call(**kwargs)
          profile = kwargs[:risk_profile]
          if profile.id == draft_id
            errors = ActiveModel::Errors.new(profile)
            errors.add(:base, 'cannot destroy')
            allow(service).to receive(:call).and_return({ success: false, errors: errors })
          end
          service
        end

        put activate_profile_path(draft_id), params: { risk_profile: activate_body(parent.name) }.to_json, headers: headers
        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['errors']).to be_present

        expect(parent.reload.description).to eq(parent_description_before)

        get "#{api_path}/#{draft_id}", headers: headers
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['risk_profile']['status']).to eq('draft')
      end
    end

    describe 'activate-profile — promote_standalone_draft' do
      it 'succeeds when the name is unchanged' do
        hex = SecureRandom.hex(4)
        standalone = workspace.change_risk_profiles.create!(
          draft_body("standalone_promote_#{hex}").merge(workspace_id: workspace.display_id)
        )
        put activate_profile_path(standalone.id), params: { risk_profile: activate_body(standalone.name) }.to_json, headers: headers
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['risk_profile']['id']).to eq(standalone.id)
        expect(JSON.parse(response.body)['risk_profile']['status']).to eq('active')
      end

      it 'returns name error when the name matches another active profile' do
        hex = SecureRandom.hex(4)
        standalone = workspace.change_risk_profiles.create!(
          draft_body("standalone_promote_#{hex}").merge(workspace_id: workspace.display_id)
        )
        other_active = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "standalone_other_active_#{hex}", workspace_id: workspace.display_id)
        )
        put activate_profile_path(standalone.id), params: { risk_profile: activate_body(other_active.name) }.to_json, headers: headers
        expect_name_error(conflicting_name: other_active.name)
      end

      it 'returns name error when the name matches another standalone draft' do
        hex = SecureRandom.hex(4)
        standalone = workspace.change_risk_profiles.create!(
          draft_body("standalone_promote_#{hex}").merge(workspace_id: workspace.display_id)
        )
        other_standalone = workspace.change_risk_profiles.create!(
          draft_body("other_standalone_#{hex}").merge(workspace_id: workspace.display_id)
        )
        put activate_profile_path(standalone.id), params: { risk_profile: activate_body(other_standalone.name) }.to_json, headers: headers
        expect_name_error(conflicting_name: other_standalone.name)
      end

      it 'returns name error when the name matches a draft that belongs to another active profile' do
        hex = SecureRandom.hex(4)
        standalone = workspace.change_risk_profiles.create!(
          draft_body("standalone_promote_#{hex}").merge(workspace_id: workspace.display_id)
        )
        parent_other = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "standalone_parent_other_#{hex}", workspace_id: workspace.display_id)
        )
        child_of_other_parent = workspace.change_risk_profiles.create!(
          draft_body("standalone_child_other_#{hex}").merge(published_risk_profile_id: parent_other.id, workspace_id: workspace.display_id)
        )
        put activate_profile_path(standalone.id), params: { risk_profile: activate_body(child_of_other_parent.name) }.to_json, headers: headers
        expect_name_error(conflicting_name: child_of_other_parent.name)
      end
    end

    describe 'save-draft — standalone draft (draft updating itself)' do
      before do
        @hex = SecureRandom.hex(4)
        @standalone_draft = workspace.change_risk_profiles.create!(
          draft_body("sd_standalone_#{@hex}").merge(workspace_id: workspace.display_id)
        )
        @other_active = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "sd_other_active_#{@hex}", workspace_id: workspace.display_id)
        )
        @other_standalone = workspace.change_risk_profiles.create!(
          draft_body("sd_other_standalone_#{@hex}").merge(workspace_id: workspace.display_id)
        )
        @parent_other = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "sd_parent_other_#{@hex}", workspace_id: workspace.display_id)
        )
        @child_of_other_parent = workspace.change_risk_profiles.create!(
          draft_body("sd_child_other_#{@hex}").merge(published_risk_profile_id: @parent_other.id, workspace_id: workspace.display_id)
        )
      end

      it 'succeeds when the name is unchanged' do
        put save_draft_path(@standalone_draft.id), params: { risk_profile: draft_body(@standalone_draft.name).merge(description: 'same name') }.to_json, headers: headers
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['risk_profile']['name']).to eq(@standalone_draft.name)
      end

      it 'returns name error when the name matches another active profile' do
        put save_draft_path(@standalone_draft.id), params: { risk_profile: draft_body(@other_active.name) }.to_json, headers: headers
        expect_name_error(conflicting_name: @other_active.name)
      end

      it 'returns name error when the name matches another standalone draft' do
        put save_draft_path(@standalone_draft.id), params: { risk_profile: draft_body(@other_standalone.name) }.to_json, headers: headers
        expect_name_error(conflicting_name: @other_standalone.name)
      end

      it 'returns name error when the name matches a draft that belongs to another active profile' do
        put save_draft_path(@standalone_draft.id), params: { risk_profile: draft_body(@child_of_other_parent.name) }.to_json, headers: headers
        expect_name_error(conflicting_name: @child_of_other_parent.name)
      end
    end

    describe 'save-draft — creating a draft for an active profile (no existing draft)' do
      before do
        @hex = SecureRandom.hex(4)
        @parent = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "sd_create_parent_#{@hex}", workspace_id: workspace.display_id)
        )
        @other_active = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "sd_create_other_active_#{@hex}", workspace_id: workspace.display_id)
        )
        @standalone_draft = workspace.change_risk_profiles.create!(
          draft_body("sd_create_standalone_#{@hex}").merge(workspace_id: workspace.display_id)
        )
        @parent_other = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "sd_create_parent_other_#{@hex}", workspace_id: workspace.display_id)
        )
        @child_of_other_parent = workspace.change_risk_profiles.create!(
          draft_body("sd_create_child_other_#{@hex}").merge(published_risk_profile_id: @parent_other.id, workspace_id: workspace.display_id)
        )
      end

      it 'succeeds when the new draft name equals the parent active profile name' do
        put save_draft_path(@parent.id), params: { risk_profile: draft_body(@parent.name) }.to_json, headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)['risk_profile']
        expect(json['published_risk_profile_id']).to eq(@parent.id)
        expect(json['name']).to eq(@parent.name)
      end

      it 'returns name error when the name matches another active profile' do
        put save_draft_path(@parent.id), params: { risk_profile: draft_body(@other_active.name) }.to_json, headers: headers
        expect_name_error(conflicting_name: @other_active.name)
      end

      it 'returns name error when the name matches a standalone draft' do
        put save_draft_path(@parent.id), params: { risk_profile: draft_body(@standalone_draft.name) }.to_json, headers: headers
        expect_name_error(conflicting_name: @standalone_draft.name)
      end

      it 'returns name error when the name matches a draft that belongs to another active profile' do
        put save_draft_path(@parent.id), params: { risk_profile: draft_body(@child_of_other_parent.name) }.to_json, headers: headers
        expect_name_error(conflicting_name: @child_of_other_parent.name)
      end
    end

    describe 'save-draft — updating an existing child draft via the active parent' do
      it 'succeeds when the name is unchanged' do
        hex = SecureRandom.hex(4)
        parent = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "sd_upd_parent_#{hex}", workspace_id: workspace.display_id)
        )
        child = workspace.change_risk_profiles.create!(
          draft_body("sd_upd_child_#{hex}").merge(published_risk_profile_id: parent.id, workspace_id: workspace.display_id)
        )
        put save_draft_path(parent.id), params: { risk_profile: child_save_draft_body(child.name) }.to_json, headers: headers
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['risk_profile']['id']).to eq(child.id)
        expect(JSON.parse(response.body)['risk_profile']['name']).to eq(child.name)
      end

      it 'succeeds when the child draft name equals the parent name' do
        hex = SecureRandom.hex(4)
        parent = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "sd_upd_parent_#{hex}", workspace_id: workspace.display_id)
        )
        child = workspace.change_risk_profiles.create!(
          draft_body("sd_upd_child_#{hex}").merge(published_risk_profile_id: parent.id, workspace_id: workspace.display_id)
        )
        put save_draft_path(parent.id), params: { risk_profile: child_save_draft_body(parent.name) }.to_json, headers: headers
        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)['risk_profile']
        expect(json['id']).to eq(child.id)
        expect(json['published_risk_profile_id']).to eq(parent.id)
        expect(json['name']).to eq(parent.name)
      end

      it 'returns name error when the name matches another active profile' do
        hex = SecureRandom.hex(4)
        parent = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "sd_upd_parent_#{hex}", workspace_id: workspace.display_id)
        )
        workspace.change_risk_profiles.create!(
          draft_body("sd_upd_child_#{hex}").merge(published_risk_profile_id: parent.id, workspace_id: workspace.display_id)
        )
        other_active = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "sd_upd_other_active_#{hex}", workspace_id: workspace.display_id)
        )
        put save_draft_path(parent.id), params: { risk_profile: child_save_draft_body(other_active.name) }.to_json, headers: headers
        expect_name_error(conflicting_name: other_active.name)
      end

      it 'returns name error when the name matches a standalone draft' do
        hex = SecureRandom.hex(4)
        parent = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "sd_upd_parent_#{hex}", workspace_id: workspace.display_id)
        )
        workspace.change_risk_profiles.create!(
          draft_body("sd_upd_child_#{hex}").merge(published_risk_profile_id: parent.id, workspace_id: workspace.display_id)
        )
        standalone_draft = workspace.change_risk_profiles.create!(
          draft_body("sd_upd_standalone_#{hex}").merge(workspace_id: workspace.display_id)
        )
        put save_draft_path(parent.id), params: { risk_profile: child_save_draft_body(standalone_draft.name) }.to_json, headers: headers
        expect_name_error(conflicting_name: standalone_draft.name)
      end

      it 'returns name error when the name matches a draft that belongs to another active profile' do
        hex = SecureRandom.hex(4)
        parent = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "sd_upd_parent_#{hex}", workspace_id: workspace.display_id)
        )
        workspace.change_risk_profiles.create!(
          draft_body("sd_upd_child_#{hex}").merge(published_risk_profile_id: parent.id, workspace_id: workspace.display_id)
        )
        parent_other = workspace.change_risk_profiles.create!(
          valid_create_params.merge(name: "sd_upd_parent_other_#{hex}", workspace_id: workspace.display_id)
        )
        child_of_other_parent = workspace.change_risk_profiles.create!(
          draft_body("sd_upd_child_other_#{hex}").merge(published_risk_profile_id: parent_other.id, workspace_id: workspace.display_id)
        )
        put save_draft_path(parent.id), params: { risk_profile: child_save_draft_body(child_of_other_parent.name) }.to_json, headers: headers
        expect_name_error(conflicting_name: child_of_other_parent.name)
      end
    end
  end
end
