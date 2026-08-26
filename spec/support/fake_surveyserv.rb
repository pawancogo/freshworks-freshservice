# frozen_string_literal: true

require 'sinatra/base'

class FakeSurveyserv < Sinatra::Base
  CSAT_SURVEYS = [
    { 'id' => 'csat-survey-1', 'name' => 'Customer Satisfaction', 'state' => 'ACTIVE', 'type' => 'csat', 'workspace_id' => 2 },
    { 'id' => 'csat-survey-2', 'name' => 'Agent Feedback', 'state' => 'ACTIVE', 'type' => 'csat', 'workspace_id' => 2 }
  ].freeze

  RISK_SURVEYS = [
    { 'id' => 'risk-survey-1', 'name' => 'Change Risk Assessment', 'state' => 'ACTIVE', 'type' => 'risk', 'workspace_id' => 2, 'risk_settings' => { 'associated_policy_ids' => [] } },
    { 'id' => 'risk-survey-2', 'name' => 'Security Risk Survey', 'state' => 'ACTIVE', 'type' => 'risk', 'workspace_id' => 2, 'risk_settings' => { 'associated_policy_ids' => [] } }
  ].freeze

  ALL_SURVEYS = (CSAT_SURVEYS + RISK_SURVEYS).freeze

  class << self
    def recorded_requests
      @recorded_requests ||= []
    end

    def reset_recorded_requests!
      @recorded_requests = []
    end

    def recorded_puts_for(survey_id)
      recorded_requests.select { |r| r[:method] == :put && r[:survey_id] == survey_id.to_s }
    end

    def last_put_for(survey_id)
      recorded_puts_for(survey_id).last
    end
  end

  get '/api/v1/surveys' do
    content_type :json
    status 200
    surveys = risk_module? ? RISK_SURVEYS : ALL_SURVEYS
    { 'surveys' => surveys, '_links' => { 'next' => nil, 'prev' => nil, 'count' => nil }, 'metadata' => nil }.to_json
  end

  get '/api/v1/surveys/:survey_id' do
    content_type :json
    survey = ALL_SURVEYS.find { |s| s['id'].to_s == params[:survey_id].to_s }
    if survey.nil? && params[:survey_id].to_s.start_with?('nonexistent')
      status 404
      return { 'success' => false, 'message' => 'Survey not found' }.to_json
    end
    survey ||= { 'id' => params[:survey_id], 'name' => 'Test Survey', 'state' => 'ACTIVE', 'risk_settings' => { 'associated_policy_ids' => [] } }
    status 200
    survey.to_json
  end

  post '/api/v1/surveys' do
    content_type :json
    body = parse_body
    status 200
    body.merge('id' => SecureRandom.uuid, 'state' => 'DRAFT').to_json
  end

  put '/api/v1/surveys/:survey_id' do
    content_type :json
    body = parse_body
    self.class.recorded_requests << {
      method: :put,
      survey_id: params[:survey_id],
      body: body,
      timestamp: Time.now.utc
    }
    status 200
    body.merge('id' => params[:survey_id]).to_json
  end

  delete '/api/v1/surveys/:survey_id' do
    content_type :json
    status 200
    {}.to_json
  end

  get '/api/v1/surveys/:survey_id/responses/:response_id' do
    content_type :json
    status 200
    {
      'id' => params[:response_id],
      'survey_id' => params[:survey_id],
      'status' => 'COMPLETE',
      'detailed_response_score' => {
        'cumulative_given_score' => 4,
        'cumulative_max_score' => 5,
        'scoring_group' => 'positive',
        'score_percent' => 80
      },
      'question_answers' => {},
      'created_at' => Time.now.utc.iso8601,
      'updated_at' => Time.now.utc.iso8601
    }.to_json
  end

  private

  def risk_module?
    request.env['HTTP_SS_MODULE'] == 'risk' || jwt_module == 'risk'
  end

  def jwt_module
    auth = request.env['HTTP_AUTHORIZATION'].to_s
    return nil unless auth.start_with?('Bearer ')

    token = auth.sub('Bearer ', '')
    payload = JWT.decode(token, nil, false).first
    payload['module']
  rescue StandardError
    nil
  end

  def parse_body
    JSON.parse(request.body.string)
  rescue StandardError
    {}
  end
end
