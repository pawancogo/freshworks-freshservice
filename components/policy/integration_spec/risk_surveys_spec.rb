# frozen_string_literal: true

RSpec.describe 'API Risk Surveys', type: :request do
  include Integration::RiskSurveyApiHelper

  before_all do
    @account = Account.first
    @account.make_current
    Workspace.primary_workspace&.make_current

    admin_role = @account.roles.account_admin_role
    @admin_user = @account.users.joins(:user_roles).where(user_roles: { role_id: admin_role.id }).first
    @admin_user ||= add_test_agent(@account, role: admin_role.id)

    @account.enable_itsm_change_risk_survey!
  end

  after(:all) do
    @account&.make_current
    @account&.clear_itsm_change_risk_survey!
  end

  let(:headers) { {} }

  before do
    headers['Authorization'] = generate_authorization_header(@admin_user)
  end

  describe 'GET /api/_/risk/surveys' do
    it 'returns only risk-module surveys when listing via risk endpoint' do
      list_risk_surveys(headers: headers)

      expect(response).to have_http_status(:ok)
      json = parse_response_body
      surveys = json['surveys']
      expect(surveys).to be_an(Array)
      expect(surveys).to all(include('type' => 'risk'))
      expect(surveys.map { |s| s['name'] }).to include('Change Risk Assessment', 'Security Risk Survey')
    end

    it 'does not return CSAT surveys in the risk listing' do
      list_risk_surveys(headers: headers)

      expect(response).to have_http_status(:ok)
      json = parse_response_body
      names = json['surveys'].map { |s| s['name'] }
      expect(names).not_to include('Customer Satisfaction', 'Agent Feedback')
    end

    it 'supports pagination parameters' do
      list_risk_surveys(headers: headers, page_size: 1)

      expect(response).to have_http_status(:ok)
      json = parse_response_body
      expect(json['surveys']).to be_an(Array)
    end

    it 'returns 403 when itsm_change_risk_survey feature flag is disabled' do
      @account.clear_itsm_change_risk_survey!

      list_risk_surveys(headers: headers)

      expect(response).to have_http_status(:forbidden)
    ensure
      @account.enable_itsm_change_risk_survey!
    end
  end

  describe 'GET /api/_/risk/surveys/:id' do
    it 'returns a single risk survey by ID' do
      get_risk_survey(id: 'risk-survey-1', headers: headers)

      expect(response).to have_http_status(:ok)
      json = parse_response_body
      expect(json).to have_key('survey')
    end

    it 'returns a survey even with a numeric ID' do
      get_risk_survey(id: 1, headers: headers)

      expect(response).to have_http_status(:ok)
      json = parse_response_body
      expect(json).to have_key('survey')
    end

    it 'returns 403 when feature flag is disabled' do
      @account.clear_itsm_change_risk_survey!

      get_risk_survey(id: 'risk-survey-1', headers: headers)

      expect(response).to have_http_status(:forbidden)
    ensure
      @account.enable_itsm_change_risk_survey!
    end
  end
end
