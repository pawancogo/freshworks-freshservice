# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Csat::SurveySandboxService, type: :service do
  let(:request_params) { { survey: { name: 'Test Survey' }, survey_id: '123', language: 'en', link: 'http://example.com/file.yaml', is_enabled: true, survey_state: 'ACTIVE', created_at: Time.zone.now, updated_at: Time.zone.now } }
  let(:service) { described_class.new(action: action, params: request_params) }
  let(:response_double) { double('Response', status: response_status, body: response_body) }
  let(:user) { double('User', id: 1) }

  before do
    allow(service).to receive(:current_user).and_return(user)
    allow(service).to receive(:current_workspace_display_id).and_return('1')
    allow(service).to receive(:headers).and_return({})
  end

  describe '#create' do
    let(:action) { :create }
    subject { service.create }

    before do
      allow(service).to receive(:payload_with_user_privileges).and_return({})
    end

    context 'when response is 201' do
      let(:response_status) { 201 }
      let(:response_body) { { 'id' => '1', '_links' => {} } }
      it 'returns rendered response' do
        expect(service).to receive(:make_client_request).and_return(response_double)
        expect(service).to receive(:render_response).with(response_body).and_return({ id: '1' })
        expect(subject).to eq(id: '1')
      end
    end

    context 'when duplicate name' do
      let(:response_status) { 400 }
      let(:response_body) { 'Duplicate survey name' }
      it 'returns duplicate_name: true' do
        expect(service).to receive(:make_client_request).and_return(response_double)
        expect(subject).to eq(duplicate_name: true)
      end
    end

    context 'when resource limit is reached' do
      let(:response_status) { nil }
      let(:response_body) { nil }
      it 'returns limit_reached: true' do
        error = StandardError.new('Resource limit exhausted')
        error.set_backtrace(['fake_line.rb:1'])
        circuitbox_error = Circuitbox::ServiceFailureError.new('survey_service', error)
        expect(service).to receive(:make_client_request).and_raise(circuitbox_error)
        expect(subject).to eq(limit_reached: true)
      end
    end

    context 'when other error occurs' do
      let(:response_status) { nil }
      let(:response_body) { nil }
      it 'returns success: false' do
        error = StandardError.new('Some other error')
        error.set_backtrace(['fake_line.rb:1'])
        circuitbox_error = Circuitbox::ServiceFailureError.new('survey_service', error)
        expect(service).to receive(:make_client_request).and_raise(circuitbox_error)
        expect(Rails.logger).to receive(:error).at_least(:once)
        expect(subject).to eq(success: false)
      end
    end

    context 'when response is not 201 and not duplicate name' do
      let(:response_status) { 400 }
      let(:response_body) { 'Some other error' }
      it 'calls render_failure_response' do
        expect(service).to receive(:make_client_request).and_return(response_double)
        expect(service).to receive(:render_failure_response).with(response_double)
        subject
      end
    end
  end

  describe '#update' do
    let(:action) { :update }
    subject { service.update }
    before { allow(service).to receive(:payload_with_user_privileges).and_return({}) }

    context 'when response is 200' do
      let(:response_status) { 200 }
      let(:response_body) { { 'id' => '1' } }
      it 'returns rendered response' do
        expect(service).to receive(:make_client_request).and_return(response_double)
        expect(service).to receive(:render_response).with(response_body).and_return({ id: '1' })
        expect(subject).to eq(id: '1')
      end
    end

    context 'when response is not 200' do
      let(:response_status) { 400 }
      let(:response_body) { 'error' }
      it 'calls render_failure_response' do
        expect(service).to receive(:make_client_request).and_return(response_double)
        expect(service).to receive(:render_failure_response).with(response_double)
        subject
      end
    end
  end

  describe '#list_translations' do
    let(:action) { :list_translations }
    subject { service.list_translations }
    before { allow(service).to receive(:payload_with_user_privileges).and_return({}) }

    context 'when response is 200' do
      let(:response_status) { 200 }
      let(:response_body) { { 'survey_translation_info' => ['en'] } }
      it 'returns translation info' do
        expect(service).to receive(:make_client_request).and_return(response_double)
        expect(subject).to eq(['en'])
      end
    end

    context 'when response is not 200' do
      let(:response_status) { 400 }
      let(:response_body) { 'error' }
      it 'calls render_failure_response' do
        expect(service).to receive(:make_client_request).and_return(response_double)
        expect(service).to receive(:render_failure_response).with(response_double)
        subject
      end
    end
  end

  describe '#import_translation' do
    let(:action) { :import_translation }
    subject { service.import_translation }
    before do
      allow(service).to receive(:payload_with_user_privileges).and_return({})
      allow(URI).to receive(:read).and_return('fake yaml content')
      allow(Faraday::UploadIO).to receive(:new).and_return(double('UploadIO'))
      allow(service).to receive(:request_params).and_return(request_params.merge(link: nil))
    end

    context 'when response is 200' do
      let(:response_status) { 200 }
      let(:response_body) { { 'imported' => true } }
      it 'returns rendered response' do
        expect(service).to receive(:make_client_request).and_return(response_double)
        expect(service).to receive(:render_response).with(response_body).and_return({ imported: true })
        expect(subject).to eq(imported: true)
      end
    end

    context 'when response is not 200' do
      let(:response_status) { 400 }
      let(:response_body) { 'error' }
      it 'calls render_failure_response' do
        expect(service).to receive(:make_client_request).and_return(response_double)
        expect(service).to receive(:render_failure_response).with(response_double)
        subject
      end
    end

    context 'when request_params has a link' do
      let(:response_status) { 200 }
      let(:response_body) { { 'imported' => true } }
      let(:fake_link) { 'fake.yaml' }

      it 'calls Faraday::UploadIO with file content' do
        uri_instance = instance_double(URI::HTTP)
        allow(URI).to receive(:parse).with(fake_link).and_return(uri_instance)
        allow(URI).to receive(:open).with(fake_link).and_return(StringIO.new('fake yaml content'))
        allow(uri_instance).to receive(:read).and_return('fake yaml content')
        allow(service).to receive(:request_params).and_return(request_params.merge(link: fake_link))
        allow(Faraday::UploadIO).to receive(:new).and_return(double('UploadIO'))
        expect(service).to receive(:make_client_request).and_return(response_double)
        expect(service).to receive(:render_response).with(response_body).and_return({ imported: true })
        expect(subject).to eq(imported: true)
      end
    end
  end

  describe '#remove_translation' do
    let(:action) { :remove_translation }
    subject { service.remove_translation }
    before { allow(service).to receive(:payload_with_user_privileges).and_return({}) }

    context 'when response is 200' do
      let(:response_status) { 200 }
      let(:response_body) { {} }
      it 'returns empty hash' do
        expect(service).to receive(:make_client_request).and_return(response_double)
        expect(subject).to eq({})
      end
    end

    context 'when response is not 200' do
      let(:response_status) { 400 }
      let(:response_body) { 'error' }
      it 'calls render_failure_response' do
        expect(service).to receive(:make_client_request).and_return(response_double)
        expect(service).to receive(:render_failure_response).with(response_double)
        subject
      end
    end
  end

  describe '#activate' do
    let(:action) { :activate }
    subject { service.activate }
    before { allow(service).to receive(:payload_with_user_privileges).and_return({}) }

    context 'when response is 202' do
      let(:response_status) { 202 }
      let(:response_body) { {} }
      it 'returns empty hash' do
        expect(service).to receive(:make_client_request).and_return(response_double)
        expect(subject).to eq({})
      end
    end

    context 'when response is not 202' do
      let(:response_status) { 400 }
      let(:response_body) { 'error' }
      it 'calls render_failure_response' do
        expect(service).to receive(:make_client_request).and_return(response_double)
        expect(service).to receive(:render_failure_response).with(response_double)
        subject
      end
    end
  end

  describe '#pause' do
    let(:action) { :pause }
    subject { service.pause }
    before { allow(service).to receive(:payload_with_user_privileges).and_return({}) }

    context 'when response is 202' do
      let(:response_status) { 202 }
      let(:response_body) { {} }
      it 'returns empty hash' do
        expect(service).to receive(:make_client_request).and_return(response_double)
        expect(subject).to eq({})
      end
    end

    context 'when response is not 202' do
      let(:response_status) { 400 }
      let(:response_body) { 'error' }
      it 'calls render_failure_response' do
        expect(service).to receive(:make_client_request).and_return(response_double)
        expect(service).to receive(:render_failure_response).with(response_double)
        subject
      end
    end
  end
end
