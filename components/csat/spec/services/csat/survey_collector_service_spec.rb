# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Csat::SurveyCollectorService, type: :service do
  let(:workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
  let(:survey_id) { Time.now.to_i }
  let(:collector_id) { Time.now.to_i }
  let(:params) do
    {
      survey_workspace_id: workspace_id,
      survey_id: survey_id,
      survey_collector_id: collector_id,
      survey_collector: { name: 'collector1' },
      collector_ids: [1, 2, 3],
      language: 'en'
    }
  end

  subject(:service) { described_class.new(action: nil, params: params) }

  let(:success_response) { double('Response', status: 200, body: { 'surveyCollectors' => %w(collector1 collector2) }) }
  let(:failure_response) { double('Response', status: 400, body: { 'error' => 'Bad Request' }) }

  describe '#bulk_fetch_collectors' do
    it 'returns surveyCollectors when response is 200' do
      allow(service).to receive(:make_client_request).and_return(success_response)
      expect(service.bulk_fetch_collectors).to eq(%w(collector1 collector2))
    end

    it 'calls render_failure_response on error' do
      allow(service).to receive(:make_client_request).and_return(failure_response)
      expect(service).to receive(:render_failure_response).with(failure_response)
      service.bulk_fetch_collectors
    end
  end

  describe '#remove_collector' do
    it 'returns empty hash on success' do
      allow(service).to receive(:make_client_request).and_return(double('Response', status: 200))
      expect(service.remove_collector).to eq({})
    end

    it 'calls render_failure_response on error' do
      allow(service).to receive(:make_client_request).and_return(failure_response)
      expect(service).to receive(:render_failure_response).with(failure_response)
      service.remove_collector
    end
  end

  describe '#update_collector' do
    it 'renders response body on success' do
      updated_body = { 'updated' => true }
      allow(service).to receive(:make_client_request).and_return(double('Response', status: 200, body: updated_body))
      expect(service.update_collector).to eq(updated_body)
    end

    it 'calls render_failure_response on failure' do
      allow(service).to receive(:make_client_request).and_return(failure_response)
      expect(service).to receive(:render_failure_response).with(failure_response)
      service.update_collector
    end
  end

  describe '#fetch_email_template' do
    it 'returns template on success' do
      email_body = { 'template' => 'Email Content' }
      allow(service).to receive(:make_client_request).and_return(double('Response', status: 200, body: email_body))
      expect(service.fetch_email_template).to eq(email_body)
    end

    it 'calls render_failure_response on error' do
      allow(service).to receive(:make_client_request).and_return(failure_response)
      expect(service).to receive(:render_failure_response).with(failure_response)
      service.fetch_email_template
    end
  end

  describe '#add_collector' do
    it 'returns new collector response on success' do
      new_collector = { 'id' => 999, 'name' => 'New Collector' }
      allow(service).to receive(:make_client_request).and_return(double('Response', status: 200, body: new_collector))
      expect(service.add_collector).to eq(new_collector)
    end

    it 'calls render_failure_response on error' do
      allow(service).to receive(:make_client_request).and_return(failure_response)
      expect(service).to receive(:render_failure_response).with(failure_response)
      service.add_collector
    end
  end
end
