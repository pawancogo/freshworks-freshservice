# frozen_string_literal: true

require_relative '../spec_helper'
require_relative '../../app/controllers/risk_profiles/risk_profiles_controller'

# type: :controller with Engine.routes; post(:create, params), get(:index, ...). Avoids full-URL routing/404.
RSpec.describe RiskProfiles::RiskProfilesController, type: :controller do
  include WorkspaceHelper

  let(:error_messages) { ErrorConstants::ERROR_MESSAGES }

  routes { RiskProfiles::Engine.routes }

  def generate_authorization_header(user)
    "Basic #{Base64.encode64("#{user.single_access_token}:X")}"
  end

  let(:account) { @account }
  let(:workspace) { @workspace }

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

  def controller_params(extra = {})
    { workspace_id: workspace.display_id, format: :json }.merge(extra)
  end

  def duplicate_risk_profile_name_message(name)
    I18n.t('js_translations.employee_onboarding.errors.name_already_exists', field_name: name.to_s.strip)
  end

  before do
    setup
    @workspace = Workspace.primary_workspace
    @request.host = @account.full_domain
    @request.headers['Authorization'] = generate_authorization_header(@agent)
    allow_any_instance_of(Workspace::Path::WebPath).to receive(:matches?).and_return(true)
    allow_any_instance_of(described_class).to receive(:check_privilege).and_return(true)
    allow_any_instance_of(Workspace).to receive(:itil_enabled?).and_return(true)
  end

  describe 'ITIL workspace requirement' do
    before do
      allow_any_instance_of(Workspace).to receive(:itil_enabled?).and_return(false)
    end

    it 'returns forbidden when workspace is not ITIL enabled' do
      get :index, params: controller_params
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'ensure_itil_workspace (ITIL enabled)' do
    it 'returns early without access_denied when workspace is ITIL enabled' do
      get :index, params: controller_params
      expect(response).to have_http_status(:ok)
    end
  end

  describe 'validate_params / extract_params' do
    it 'returns errors when risk_profile param is missing (extract_params returns empty hash)' do
      post :create, params: controller_params
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
    end

    it 'returns errors when risk_profile param is blank' do
      post :create, params: controller_params(risk_profile: {})
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
    end

    it 'uses permit! when nested config and score_conditions are ActionController::Parameters' do
      cfg = ActionController::Parameters.new(
        'type' => 1,
        'weightage_distribution' => { 'subject' => 50, 'status' => 50 }
      )
      sc = ActionController::Parameters.new(valid_create_params[:score_conditions].deep_stringify_keys)
      risk_profile = ActionController::Parameters.new(
        valid_create_params.except(:config, :score_conditions).stringify_keys.merge(
          'config' => cfg,
          'score_conditions' => sc
        )
      )
      post :create, params: controller_params.merge(risk_profile: risk_profile)
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      expect(json['risk_profile']['name']).to eq('New Risk Profile')
    end
  end

  describe 'Create Risk Profile Test Cases' do

    it 'creates a risk profile with valid params' do
      post :create, params: controller_params(risk_profile: valid_create_params)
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
      post :create, params: controller_params(risk_profile: payload)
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
      post :create, params: controller_params(risk_profile: valid_create_params.merge(workspace_id: workspace.display_id, name: 'Risk Profile Title'))
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      expect(json['risk_profile']['name']).to eq('Risk Profile Title')

      post :create, params: controller_params(risk_profile: valid_create_params.merge(workspace_id: workspace.display_id, name: 'Risk Profile Title'))
      expect(response.code).to eq('400')

      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('name')
      expect(json['errors'][0]['message']).to include(duplicate_risk_profile_name_message('Risk Profile Title'))
    end

    it 'Verify optional description field for new profiles with nil description' do
      post :create, params: controller_params(risk_profile: valid_create_params.except(:description).merge(name: 'Risk Profile Title with nil description', description: nil))
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      expect(json['risk_profile']['id']).to be_present
      expect(json['risk_profile']['description']).to eq('')

    end

    it 'Verify optional description field for new profiles with empty description' do
      post :create, params: controller_params(risk_profile: valid_create_params.merge(name: 'Risk Profile Title with empty description', description: ''))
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
      post :create, params: controller_params(risk_profile: payload)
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
      post :create, params: controller_params(risk_profile: payload)
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
    end

    it 'Verify risk profile creation failure if name is not present' do
      post :create, params: controller_params(risk_profile: valid_create_params.except(:name).merge(name: ''))
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('name')
      expect(json['errors'][0]['message']).to include(error_messages[:blank])
    end

    it 'Verify risk profile creation failure if config is not present' do
      post :create, params: controller_params(risk_profile: valid_create_params.except(:config))
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('config')
      expect(json['errors'][0]['message']).to include(error_messages[:blank])
    end

    it 'Verify risk profile creation failure if score_conditions is not present' do
      post :create, params: controller_params(risk_profile: valid_create_params.except(:score_conditions))
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('score_conditions')
      expect(json['errors'][0]['message']).to include(error_messages[:blank])
    end

    it 'Verify risk profile creation failure if config is empty string' do
      post :create, params: controller_params(risk_profile: valid_create_params.merge(config: ''))
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('config')
    end

    it 'Verify risk profile creation failure if score_conditions is empty string' do
      post :create, params: controller_params(risk_profile: valid_create_params.merge(score_conditions: ''))
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('score_conditions')
    end

    it 'Verify risk profile creation failure if module_type is not present' do
      post :create, params: controller_params(risk_profile: valid_create_params.merge(module_type: 'invalid_module'))
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('module_type')
      expect(json['errors'][0]['message']).to include((error_messages[:not_included] % { list: 'change' }))
    end

    it 'Verify risk profile creation failure if status is not present' do
      post :create, params: controller_params(risk_profile: valid_create_params.merge(status: 'invalid_status'))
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
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }
              ]
            },
            'status' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => -5, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }
              ]
            }
          }
        }
      )
      post :create, params: controller_params(risk_profile: payload)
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
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }
              ]
            },
            'status' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 15, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }
              ]
            }
          }
        }
      )
      post :create, params: controller_params(risk_profile: payload)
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
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }
              ]
            },
            'status' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }
              ]
            }
          }
        }
      )
      post :create, params: controller_params(risk_profile: payload)
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('score_conditions')
      expect(json['errors'][0]['message']).to include(error_messages[:not_a_number])
    end

    it 'Verify saving risk profile with special characters in title and description' do
      special_name = "Risk @#$%^&*()_+-={}[]|\\:\";~?,./ Profile #{SecureRandom.hex(4)}"
      special_description = 'Desc @#$%^&*()_+-={}[]|\\:";~?,./ with special chars'
      payload = valid_create_params.merge(
        name: special_name,
        description: special_description
      )
      post :create, params: controller_params(risk_profile: payload)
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
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }
              ]
            },
            'status' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }
              ]
            }
          }
        }
      )
      post :create, params: controller_params(risk_profile: payload)
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['message']).to include(error_messages[:invalid])
    end

    it 'Verify saving a risk profile as draft with no parameters configured' do
      payload = {
        name: "Draft no params #{SecureRandom.hex(4)}",
        description: 'Draft with no parameters',
        module_type: 'change',
        status: 'draft',
        config: { 'type' => 1, 'weightage_distribution' => {} },
        score_conditions: { 'field_conditions' => {} }
      }
      post :create, params: controller_params(risk_profile: payload)
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      profile = json['risk_profile']
      expect(profile['status']).to eq('draft')
    end

    it 'Verify saving a risk profile as draft with parameters but no scoring rules' do
      payload = {
        name: "Draft no scoring #{SecureRandom.hex(4)}",
        description: 'Draft with params but no scoring rules',
        module_type: 'change',
        status: 'draft',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50, 'status' => 50 } },
        score_conditions: { 'field_conditions' => {} }
      }
      post :create, params: controller_params(risk_profile: payload)
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      profile = json['risk_profile']
      expect(profile).to include(
        'status' => 'draft',
        'config' => { 'type' => 1, 'weightage_distribution' => { 'subject' => 50, 'status' => 50 } }
      )
    end

    it 'Verify saving a risk profile as draft with incomplete distributed weights' do
      payload = {
        name: "Draft incomplete weights #{SecureRandom.hex(4)}",
        description: 'Draft with only some params having weights',
        module_type: 'change',
        status: 'draft',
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
      }
      post :create, params: controller_params(risk_profile: payload)
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      profile = json['risk_profile']
      expect(profile).to include('status' => 'draft')
      expect(profile['config']['weightage_distribution']).to eq({ 'subject' => 50 })
    end

    it 'Verify saving a risk profile as draft with total weight not summing to 100' do
      payload = {
        name: "Draft bad sum #{SecureRandom.hex(4)}",
        description: 'Draft with weights totaling 70',
        module_type: 'change',
        status: 'draft',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 30, 'status' => 40 } },
        score_conditions: {
          'field_conditions' => {
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }
              ]
            },
            'status' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }
              ]
            }
          }
        }
      }
      post :create, params: controller_params(risk_profile: payload)
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      profile = json['risk_profile']
      expect(profile).to include(
        'status' => 'draft',
        'config' => { 'type' => 1, 'weightage_distribution' => { 'subject' => 30, 'status' => 40 } }
      )
    end

    it 'Verify saving a risk profile as draft with incompletely configured scoring rule' do
      payload = {
        name: "Draft incomplete scoring #{SecureRandom.hex(4)}",
        description: 'Draft with scoring rule missing conditions',
        module_type: 'change',
        status: 'draft',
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
                { 'match_type' => 'any' }
              ]
            }
          }
        }
      }
      post :create, params: controller_params(risk_profile: payload)
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      profile = json['risk_profile']
      expect(profile['status']).to eq('draft')
    end

    it 'Verify draft risk profile requires unique name across draft profiles' do
      draft_name = "Draft unique name #{SecureRandom.hex(4)}"
      draft_payload = valid_create_params.merge(
        name: draft_name,
        status: 'draft',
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
      )
      post :create, params: controller_params(risk_profile: draft_payload)
      expect(response).to have_http_status(:created)

      post :create, params: controller_params(risk_profile: draft_payload)
      expect(response.code).to eq('400')
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('name')
      expect(json['errors'][0]['message']).to include(duplicate_risk_profile_name_message(draft_name))
    end

    it 'Verify draft risk profile requires unique name across active profiles' do
      active_name = "Active unique name #{SecureRandom.hex(4)}"
      active_payload = valid_create_params.merge(name: active_name)
      post :create, params: controller_params(risk_profile: active_payload)
      expect(response).to have_http_status(:created)

      draft_payload = valid_create_params.merge(
        name: active_name,
        status: 'draft',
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
      )
      post :create, params: controller_params(risk_profile: draft_payload)
      expect(response.code).to eq('400')
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('name')
      expect(json['errors'][0]['message']).to include(duplicate_risk_profile_name_message(active_name))
    end

    it 'Verify error message when trying to save a profile with duplicate parameter names' do
      payload = valid_create_params.merge(
        name: "Duplicate param #{SecureRandom.hex(4)}",
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50, 'status' => 50 } },
        score_conditions: {
          'field_conditions' => {
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }
              ]
            },
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'y' }] }
              ]
            }
          }
        }
      )
      post :create, params: controller_params(risk_profile: payload)
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
    end

    it 'Verify error message when trying to save a profile with duplicate parameter names in score_conditions' do
      payload = valid_create_params.merge(
        name: "Duplicate weightage param #{SecureRandom.hex(4)}",
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 60, 'status' => 40 } },
        score_conditions: {
          'field_conditions' => {
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }
              ]
            },
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }
              ]
            }
          }
        }
      )
      post :create, params: controller_params(risk_profile: payload)
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
    end

    it 'Verify maximum character limit for title field' do
      long_name = 'a' * 256
      payload = valid_create_params.merge(name: long_name)
      post :create, params: controller_params(risk_profile: payload)
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('name')
    end

    it 'Verify maximum character limit for description field' do
      long_description = 'a' * 65_536
      payload = valid_create_params.merge(
        name: "Long desc #{SecureRandom.hex(4)}",
        description: long_description
      )
      post :create, params: controller_params(risk_profile: payload)
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('description')
    end

    it 'Verify error when weightage_distribution has a float value' do
      payload = valid_create_params.merge(
        name: "Float weight #{SecureRandom.hex(4)}",
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50.5, 'status' => 49.5 } },
        score_conditions: {
          'field_conditions' => {
            'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] },
            'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] }
          }
        }
      )
      post :create, params: controller_params(risk_profile: payload)
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
    end

    it 'Verify error when weightage_distribution has a value greater than 100' do
      payload = valid_create_params.merge(
        name: "Weight over 100 #{SecureRandom.hex(4)}",
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 150 } },
        score_conditions: {
          'field_conditions' => {
            'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] }
          }
        }
      )
      post :create, params: controller_params(risk_profile: payload)
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
    end

    it 'Verify error when weightage_distribution has a negative value' do
      payload = valid_create_params.merge(
        name: "Negative weight #{SecureRandom.hex(4)}",
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => -10, 'status' => 110 } },
        score_conditions: {
          'field_conditions' => {
            'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] },
            'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] }
          }
        }
      )
      post :create, params: controller_params(risk_profile: payload)
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
    end

    it 'Verify creating a standalone draft risk profile' do
      draft_payload = valid_create_params.merge(
        name: "Standalone Draft #{SecureRandom.hex(4)}",
        status: 'draft'
      )
      post :create, params: controller_params(risk_profile: draft_payload)
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      profile = json['risk_profile']
      expect(profile['status']).to eq('draft')
      expect(profile['published_risk_profile_id']).to be_nil
    end

    it 'Verify error when config type is neither 1 nor 2' do
      payload = valid_create_params.merge(
        name: "Invalid type #{SecureRandom.hex(4)}",
        config: { 'type' => 5, 'weightage_distribution' => { 'subject' => 50, 'status' => 50 } }
      )
      post :create, params: controller_params(risk_profile: payload)
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'][0]['field']).to include('config')
      expect(json['errors'][0]['message']).to include(error_messages[:inclusion])
    end

    # it 'Verify same name is allowed in different workspaces' do
    #   profile_name = "Cross workspace profile #{SecureRandom.hex(4)}"
    #   workspace.change_risk_profiles.create!(valid_create_params.merge(name: profile_name, workspace_id: workspace.display_id))

    #   second_workspace = create_workspaces(name: 'Second WS RiskProfiles', template_type: Workspace::TEMPLATE_TYPE[:it], primary: false)
    #   allow_any_instance_of(described_class).to receive(:current_workspace).and_return(second_workspace)
    #   allow_any_instance_of(described_class).to receive(:check_user_workspace).and_return(true)

    #   post :create, params: { workspace_id: second_workspace.display_id, format: :json, risk_profile: valid_create_params.merge(name: profile_name) }
    #   expect(response).to have_http_status(:created)
    #   json = JSON.parse(response.body)
    #   expect(json['risk_profile']['name']).to eq(profile_name)
    #   expect(json['risk_profile']['workspace_id']).to eq(second_workspace.display_id)
    # end
  end

  describe 'GET Risk Profile API' do
    it 'returns the risk profile' do
      profile = workspace.change_risk_profiles.create!(valid_create_params.merge(workspace_id: workspace.display_id))
      get :show, params: controller_params(id: profile.id)
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json).to have_key('risk_profile')
      expect(json['risk_profile']['id']).to eq(profile.id)
    end
  end

  describe 'PUT Update Risk Profile API' do
    it 'updates the risk profile name and description' do
      profile = workspace.change_risk_profiles.create!(valid_create_params.merge(workspace_id: workspace.display_id))
      full_update_payload = valid_create_params.merge(
        name: 'Updated Name',
        description: 'Updated Description'
      )
      put :update, params: controller_params(id: profile.id, risk_profile: full_update_payload)
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['risk_profile']).to include(
        'name' => 'Updated Name',
        'description' => 'Updated Description',
        'module_type' => 'change',
        'status' => 'active'
      )
      expect(json['risk_profile']['config']).to be_present
      expect(json['risk_profile']['score_conditions']).to be_present
    end

    it 'Verify that edits to a draft profile can be saved and published' do
      # Step 1: Create a draft risk profile
      draft_payload = {
        name: "Draft to publish #{SecureRandom.hex(4)}",
        description: 'Initial draft description',
        module_type: 'change',
        status: 'draft',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50 } },
        score_conditions: {
          'field_conditions' => {
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 3, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'draft' }] }
              ]
            }
          }
        }
      }
      post :create, params: controller_params(risk_profile: draft_payload)
      expect(response).to have_http_status(:created)
      create_json = JSON.parse(response.body)
      draft_profile = create_json['risk_profile']
      puts "draft_profile - #{draft_profile}"
      draft_id = draft_profile['id']
      puts "draft_id - #{draft_id}"
      expect(draft_profile['status']).to eq('draft')

      # Step 2: Update the draft with changes and publish it by setting status to active
      publish_payload = valid_create_params.merge(
        name: draft_payload[:name],
        description: 'Published description with edits',
        status: 'active',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 60, 'status' => 40 } },
        score_conditions: {
          'field_conditions' => {
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 8, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'published' }] }
              ]
            },
            'status' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }
              ]
            }
          }
        }
      )
      put :update, params: controller_params(id: draft_id, risk_profile: publish_payload)
      puts "response - #{response.body}"
      expect(response).to have_http_status(:ok)
      publish_json = JSON.parse(response.body)
      published_profile = publish_json['risk_profile']

      # The draft should now be active with the updated values
      expect(published_profile['id']).to eq(draft_id)
      expect(published_profile).to include(
        'status' => 'active',
        'description' => 'Published description with edits',
        'config' => { 'type' => 1, 'weightage_distribution' => { 'subject' => 60, 'status' => 40 } },
        'score_conditions' => {
          'field_conditions' => {
            'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 8, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'published' }] }] },
            'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] }
          }
        }
      )

      # Verify in the database
      reloaded = workspace.change_risk_profiles.find(draft_id)
      expect(reloaded).to have_attributes(status: 'active', description: 'Published description with edits')
    end

    it 'Verify adding new parameters to risk profile with manual weights' do
      create_payload = valid_create_params.merge(
        name: 'Risk profile updating with manual weights',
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
      post :create, params: controller_params(risk_profile: create_payload)
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      profile_id = json['risk_profile']['id']
      expect(json['risk_profile']['config']['weightage_distribution'].keys).to contain_exactly('subject')

      update_payload = valid_create_params.merge(
        name: create_payload[:name],
        config: {
          'type' => 1,
          'weightage_distribution' => { 'subject' => 20, 'status' => 50, 'priority' => 30 }
        },
        score_conditions: {
          'field_conditions' => {
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }
              ]
            },
            'status' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 9, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }
              ]
            },
            'priority' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'priority', 'operator' => 'equals', 'value' => 'high' }] }
              ]
            }
          }
        }
      )
      put :update, params: controller_params(id: profile_id, risk_profile: update_payload)
      expect(response).to have_http_status(:ok)
      updated_json = JSON.parse(response.body)
      profile = updated_json['risk_profile']
      expect(profile).to include(
        'config' => { 'type' => 1, 'weightage_distribution' => { 'subject' => 20, 'status' => 50, 'priority' => 30 } },
        'score_conditions' => {
          'field_conditions' => {
            'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] },
            'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 9, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] },
            'priority' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'priority', 'operator' => 'equals', 'value' => 'high' }] }] }
          }
        }
      )
    end

    it 'Verify adding new parameters to risk profile with equal weights' do
      create_payload = valid_create_params.merge(
        name: "Equal weights add param #{SecureRandom.hex(4)}",
        config: { 'type' => 2, 'weightage_distribution' => { 'subject' => 1 } },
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
      post :create, params: controller_params(risk_profile: create_payload)
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      profile_id = json['risk_profile']['id']
      expect(json['risk_profile']['config']['weightage_distribution'].keys).to contain_exactly('subject')

      update_payload = valid_create_params.merge(
        name: create_payload[:name],
        config: {
          'type' => 2,
          'weightage_distribution' => { 'subject' => 1, 'status' => 1, 'priority' => 1 }
        },
        score_conditions: {
          'field_conditions' => {
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }
              ]
            },
            'status' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }
              ]
            },
            'priority' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'priority', 'operator' => 'equals', 'value' => 'high' }] }
              ]
            }
          }
        }
      )
      put :update, params: controller_params(id: profile_id, risk_profile: update_payload)
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      profile = json['risk_profile']
      expect(profile).to include(
        'config' => { 'type' => 2, 'weightage_distribution' => { 'subject' => 1, 'status' => 1, 'priority' => 1 } },
        'score_conditions' => {
          'field_conditions' => {
            'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] },
            'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] },
            'priority' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'priority', 'operator' => 'equals', 'value' => 'high' }] }] }
          }
        }
      )
    end

    it 'Verify removing parameters from risk profile with manual weights' do
      create_payload = valid_create_params.merge(
        name: "Manual weights remove param #{SecureRandom.hex(4)}",
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 20, 'status' => 50, 'priority' => 30 } },
        score_conditions: {
          'field_conditions' => {
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }
              ]
            },
            'status' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 9, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }
              ]
            },
            'priority' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'priority', 'operator' => 'equals', 'value' => 'high' }] }
              ]
            }
          }
        }
      )
      post :create, params: controller_params(risk_profile: create_payload)
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      profile_id = json['risk_profile']['id']
      expect(json['risk_profile']['config']['weightage_distribution'].keys).to contain_exactly('subject', 'status', 'priority')
      expect(json['risk_profile']['score_conditions']['field_conditions'].keys).to contain_exactly('subject', 'status', 'priority')

      update_payload = valid_create_params.merge(
        name: create_payload[:name],
        config: {
          'type' => 1,
          'weightage_distribution' => { 'subject' => 100 }
        },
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
      put :update, params: controller_params(id: profile_id, risk_profile: update_payload)
      expect(response).to have_http_status(:ok)
      updated_json = JSON.parse(response.body)
      profile = updated_json['risk_profile']
      expect(profile).to include(
        'config' => { 'type' => 1, 'weightage_distribution' => { 'subject' => 100 } },
        'score_conditions' => {
          'field_conditions' => {
            'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] }
          }
        }
      )
    end

    it 'Verify removing parameters from risk profile with equal weights' do
      create_payload = valid_create_params.merge(
        name: "Equal weights remove param #{SecureRandom.hex(4)}",
        config: { 'type' => 2, 'weightage_distribution' => { 'subject' => 1, 'status' => 1, 'priority' => 1 } },
        score_conditions: {
          'field_conditions' => {
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }
              ]
            },
            'status' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }
              ]
            },
            'priority' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'priority', 'operator' => 'equals', 'value' => 'high' }] }
              ]
            }
          }
        }
      )
      post :create, params: controller_params(risk_profile: create_payload)
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      profile_id = json['risk_profile']['id']
      expect(json['risk_profile']['config']['weightage_distribution'].keys).to contain_exactly('subject', 'status', 'priority')
      expect(json['risk_profile']['score_conditions']['field_conditions'].keys).to contain_exactly('subject', 'status', 'priority')

      update_payload = valid_create_params.merge(
        name: create_payload[:name],
        config: {
          'type' => 2,
          'weightage_distribution' => { 'subject' => 1 }
        },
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
      put :update, params: controller_params(id: profile_id, risk_profile: update_payload)
      expect(response).to have_http_status(:ok)
      updated_json = JSON.parse(response.body)
      profile = updated_json['risk_profile']
      expect(profile).to include(
        'config' => { 'type' => 2, 'weightage_distribution' => { 'subject' => 1 } },
        'score_conditions' => {
          'field_conditions' => {
            'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 10, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] }
          }
        }
      )
    end

    it 'Verify that edits to a draft profile can be saved as a draft' do
      # Step 1: Create a draft risk profile
      draft_payload = {
        name: "Editable draft #{SecureRandom.hex(4)}",
        description: 'Original draft description',
        module_type: 'change',
        status: 'draft',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50 } },
        score_conditions: {
          'field_conditions' => {
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 3, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'initial' }] }
              ]
            }
          }
        }
      }
      post :create, params: controller_params(risk_profile: draft_payload)
      expect(response).to have_http_status(:created)
      create_json = JSON.parse(response.body)
      draft_id = create_json['risk_profile']['id']
      expect(create_json['risk_profile']['status']).to eq('draft')

      # Step 2: Update the draft while keeping it as a draft
      update_payload = {
        name: draft_payload[:name],
        description: 'Updated draft description',
        module_type: 'change',
        status: 'draft',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 60, 'status' => 40 } },
        score_conditions: {
          'field_conditions' => {
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 8, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'edited' }] }
              ]
            },
            'status' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }
              ]
            }
          }
        }
      }
      put :update, params: controller_params(id: draft_id, risk_profile: update_payload)
      expect(response).to have_http_status(:ok)
      update_json = JSON.parse(response.body)
      updated_profile = update_json['risk_profile']

      expect(updated_profile['id']).to eq(draft_id)
      expect(updated_profile).to include(
        'status' => 'draft',
        'description' => 'Updated draft description',
        'config' => { 'type' => 1, 'weightage_distribution' => { 'subject' => 60, 'status' => 40 } },
        'score_conditions' => {
          'field_conditions' => {
            'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 8, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'edited' }] }] },
            'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] }
          }
        }
      )

      # Verify in the database it is still a draft
      reloaded = workspace.change_risk_profiles.find(draft_id)
      expect(reloaded).to have_attributes(status: 'draft', description: 'Updated draft description')
    end

    it 'Verify error when updating a profile that does not exist' do
      update_payload = valid_create_params.merge(name: 'Ghost Profile', description: 'Does not exist')
      put :update, params: controller_params(id: 999_999, risk_profile: update_payload)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'List risk profiles' do
    before do
      base_params = {
        workspace_id: workspace.display_id,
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
      }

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
      get :index, params: controller_params
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      profiles = json['risk_profiles']
      expect(profiles.length).to eq(5)
      statuses = profiles.map { |p| p['status'] }.uniq.sort
      expect(statuses).to eq(%w[active draft])

      names = profiles.map { |p| p['name'] }
      expect(names).to include(*%w[risk_profile_active_1 risk_profile_active_2 risk_profile_active_3 risk_profile_draft_1 risk_profile_draft_2])
    end

    it 'Verify admin can search profiles by name using search_term' do
      get :index, params: controller_params(search_term: 'draft')
      expect(response).to have_http_status(:ok)
      profiles = JSON.parse(response.body)['risk_profiles']

      expect(profiles.length).to eq(2)
      names = profiles.map { |p| p['name'] }
      expect(names).to match_array(%w[risk_profile_draft_1 risk_profile_draft_2])

      get :index, params: controller_params(search_term: 'active_1')
      expect(response).to have_http_status(:ok)
      profiles = JSON.parse(response.body)['risk_profiles']

      expect(profiles.length).to eq(1)
      expect(profiles.first['name']).to eq('risk_profile_active_1')

      get :index, params: controller_params(search_term: 'nonexistent')
      expect(response).to have_http_status(:ok)
      profiles = JSON.parse(response.body)['risk_profiles']

      expect(profiles.length).to eq(0)
    end

    it 'Verify draft profile with parent is not listed individually and appears under draft_risk_profile of parent' do
      parent = workspace.change_risk_profiles.create!(
        name: "Parent for draft listing #{SecureRandom.hex(4)}",
        module_type: 'change',
        status: 'active',
        workspace_id: workspace.display_id,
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

      draft = workspace.change_risk_profiles.create!(
        name: "Draft of parent #{SecureRandom.hex(4)}",
        module_type: 'change',
        status: 'draft',
        published_risk_profile_id: parent.id,
        workspace_id: workspace.display_id,
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 80 } },
        score_conditions: {
          'field_conditions' => {
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'draft' }] }
              ]
            }
          }
        }
      )

      get :index, params: controller_params
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      profiles = json['risk_profiles']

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
  end

  describe 'DELETE destroy' do
    it 'Verify deleting the risk profile' do
      profile = workspace.change_risk_profiles.create!(valid_create_params.merge(workspace_id: workspace.display_id))
      puts "profile.inspect: #{profile.inspect}"
      delete :destroy, params: controller_params(id: profile.id)
      puts "response.body: #{response.body}"
      puts "response.inspect: #{response.inspect}"
      expect(response).to have_http_status(:ok)
      expect(workspace.change_risk_profiles.find_by(id: profile.id)).to be_nil
    end

    it 'Verify deleting an unavailable profile returns not found' do
      delete :destroy, params: controller_params(id: 999_999)
      expect(response).to have_http_status(:not_found)
    end

    it 'Verify error response when destroy fails' do
      profile = workspace.change_risk_profiles.create!(valid_create_params.merge(workspace_id: workspace.display_id))
      allow_any_instance_of(RiskProfiles::RiskProfile).to receive(:destroy).and_return(false)

      delete :destroy, params: controller_params(id: profile.id)
      expect(response).not_to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json).to have_key('message')
    end
  end

  describe 'PUT save_draft' do
    it 'invokes SaveDraftService and renders the draft risk profile' do
      parent_payload = valid_create_params.merge(name: "Parent for save-draft cov #{SecureRandom.hex(4)}", status: 'active')
      post :create, params: controller_params(risk_profile: parent_payload)
      expect(response).to have_http_status(:created)
      parent_id = JSON.parse(response.body)['risk_profile']['id']

      draft_save_payload = {
        name: "#{parent_payload[:name]} draft",
        description: 'Draft for controller coverage',
        module_type: 'change',
        status: 'draft',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50 } },
        score_conditions: {
          'field_conditions' => {
            'subject' => {
              'condition_groups' => [
                { 'match_type' => 'any', 'score' => 4, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'new' }] }
              ]
            }
          }
        }
      }

      put :save_draft, params: controller_params(id: parent_id, risk_profile: draft_save_payload)
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)['risk_profile']
      expect(json['status']).to eq('draft')
      expect(json['published_risk_profile_id']).to eq(parent_id)
    end

    it 'allows save-draft when weights do not sum to 100 (structural validators not run for save-draft)' do
      draft_payload = {
        name: "Draft ctrl structural #{SecureRandom.hex(4)}",
        module_type: 'change',
        status: 'draft',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50 } },
        score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 3, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'x' }] }] } } }
      }
      post :create, params: controller_params(risk_profile: draft_payload)
      expect(response).to have_http_status(:created)
      draft_id = JSON.parse(response.body)['risk_profile']['id']

      save_payload = valid_create_params.merge(
        name: draft_payload[:name],
        status: 'draft',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 30, 'status' => 40 } },
        score_conditions: { 'field_conditions' => {} }
      )
      put :save_draft, params: controller_params(id: draft_id, risk_profile: save_payload)
      expect(response).to have_http_status(:ok)
    end
  end

  describe 'PUT activate_profile' do
    it 'invokes ActivateService and promotes standalone draft to active' do
      draft_payload = {
        name: "Standalone draft activate cov #{SecureRandom.hex(4)}",
        description: 'Draft before activation',
        module_type: 'change',
        status: 'draft',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50 } },
        score_conditions: { 'field_conditions' => { 'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 3, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'draft' }] }] } } }
      }
      post :create, params: controller_params(risk_profile: draft_payload)
      expect(response).to have_http_status(:created)
      draft_id = JSON.parse(response.body)['risk_profile']['id']

      activate_payload = valid_create_params.merge(
        name: draft_payload[:name],
        description: 'Published description via activate-profile',
        status: 'active',
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 60, 'status' => 40 } },
        score_conditions: { 'field_conditions' => {
          'subject' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 8, 'conditions' => [{ 'name' => 'subject', 'operator' => 'contains', 'value' => 'published' }] }] },
          'status' => { 'condition_groups' => [{ 'match_type' => 'any', 'score' => 5, 'conditions' => [{ 'name' => 'status', 'operator' => 'equals', 'value' => 'open' }] }] }
        } }
      )
      put :activate_profile, params: controller_params(id: draft_id, risk_profile: activate_payload)
      expect(response).to have_http_status(:ok)
      published = JSON.parse(response.body)['risk_profile']
      expect(published['id']).to eq(draft_id)
      expect(published['status']).to eq('active')
    end
  end

  describe 'GET fetch_associated_policies' do
    it 'returns policies and meta (policy_attribute + risk_profile_ids + status: :published)' do
      profile = workspace.change_risk_profiles.create!(valid_create_params.merge(workspace_id: workspace.display_id))

      get :fetch_associated_policies, params: controller_params(id: profile.id)
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['policies']).to eq([])
      expect(json['meta']['total_entries']).to eq(0)
    end

    it 'renders policy_details from FetchAssociatedPoliciesService (only_count_flag: false)' do
      profile = workspace.change_risk_profiles.create!(valid_create_params.merge(workspace_id: workspace.display_id))
      policy_row = {
        id: 42,
        name: 'Change Risk Policy',
        workspace_id: workspace.display_id,
        active: true,
        is_default: false,
        status: 'published'
      }
      service_payload = {
        profile.id => {
          policy_details: [policy_row],
          count: 1
        }
      }
      service_instance = instance_double(Policy::Policies::FetchAssociatedPoliciesService)
      allow(Policy::Policies::FetchAssociatedPoliciesService).to receive(:new).with(
        policy_attribute: 'action_data',
        risk_profile_ids: [profile.id],
        status: :published,
        only_count_flag: false
      ).and_return(service_instance)
      allow(service_instance).to receive(:call).and_return(service_payload)

      get :fetch_associated_policies, params: controller_params(id: profile.id)
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['policies'].size).to eq(1)
      expect(json['policies'].first['id']).to eq(42)
      expect(json['policies'].first['name']).to eq('Change Risk Policy')
      expect(json['meta']['total_entries']).to eq(1)
    end

    it 'returns empty policies when service omits this profile id (dig policy_details || [])' do
      profile = workspace.change_risk_profiles.create!(valid_create_params.merge(workspace_id: workspace.display_id))
      service_instance = instance_double(Policy::Policies::FetchAssociatedPoliciesService)
      allow(Policy::Policies::FetchAssociatedPoliciesService).to receive(:new).and_return(service_instance)
      allow(service_instance).to receive(:call).and_return({})

      get :fetch_associated_policies, params: controller_params(id: profile.id)
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['policies']).to eq([])
      expect(json['meta']['total_entries']).to eq(0)
    end

    it 'returns empty policies when profile id present but policy_details is absent' do
      profile = workspace.change_risk_profiles.create!(valid_create_params.merge(workspace_id: workspace.display_id))
      service_instance = instance_double(Policy::Policies::FetchAssociatedPoliciesService)
      allow(Policy::Policies::FetchAssociatedPoliciesService).to receive(:new).and_return(service_instance)
      allow(service_instance).to receive(:call).and_return({ profile.id => { count: 0 } })

      get :fetch_associated_policies, params: controller_params(id: profile.id)
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['policies']).to eq([])
      expect(json['meta']['total_entries']).to eq(0)
    end
  end

  it 'calls risk_profiles_engine.url_for for engine_url_for' do
    expect(controller).to receive_message_chain(:risk_profiles_engine, :url_for).with(only_path: false)
    controller.send(:engine_url_for)
  end
end
