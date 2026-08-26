# frozen_string_literal: true
require 'spec_helper'
module Csat
  RSpec.describe ScheduledFixtureService, type: :service do
    let(:service) { described_class.new(params: { workspace_id: Workspace.primary_workspace_display_id }).call }

    context 'signup' do
      before(:each) do
        allow_any_instance_of(Portal).to receive(:logo_url_from_cache).and_return('http://something.com/images/logo.svg')
        allow_any_instance_of(Portal).to receive(:favicon_url_from_cache).and_return('http://something.com/images/favicon.ico')
        allow_any_instance_of(SurveyService).to receive(:upload_image).and_return({ success: true })
      end

      it 'should not create trigger when survey is not seeded' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(proxy_obj(status: 400))
        expect(service).to be_nil
      end

      it 'should not create a trigger when the survey state is not changed' do
        proxy_instance = instance_double(Proxy)

        allow(proxy_instance).to receive(:call).and_return(
          proxy_obj(status: 201, body: { 'id': Time.now.to_i }),
          proxy_obj(status: 400)
        )
        allow(Proxy).to receive(:new).and_return(proxy_instance)
        expect(service).to be_nil
      end

      it 'should create a trigger when the survey created and state change' do
        proxy_instance = instance_double(Proxy)
        name = Faker::Name.name
        allow(proxy_instance).to receive(:call).and_return(
          proxy_obj(status: 201, body: { 'id' => Time.now.to_i, 'name' => name, 'workspace_id' => Workspace.primary_workspace_display_id }),
          proxy_obj(status: 202)
        )
        allow(Proxy).to receive(:new).and_return(proxy_instance)
        trigger_count = @account.survey_triggers.count
        service

        expect(@account.survey_triggers.count).to eql(trigger_count + 1)
        survey_trigger = @account.survey_triggers.last
        expect(survey_trigger.channels.length).to eq(1)
      end

      context 'thank you image upload' do
        let(:thanks_img) { instance_double('ThanksImg', id: 101, content_file_name: 'image.png', content: content) }
        let(:content) { instance_double('Content', path: 'path/to/image', bucket_name: 'bucket-name') }
        let(:response_target) { Rails.root.join('tmp/image.png').to_s }
        let(:migrated_survey) do
          {
            'id' => Time.now.to_i,
            'question_details' => {
              'questions' => [
                { 'name' => 'TY_0', 'id' => 'question-456', 'type_info' => { 'meta' => {} } }
              ]
            }
          }
        end
        let(:upload_io) { instance_double(Faraday::UploadIO) }
        let(:thank_you_service) { described_class.new(params: { workspace_id: Workspace.primary_workspace_display_id }) }

        before(:each) do
          allow(AssetHelper).to receive(:cdn_url).and_return('http://dummy_cdn.com/image.png')
          allow(thank_you_service).to receive(:get_image_content).and_return('http://dummy_cdn.com/image.png')
        end

        it 'should verify thank you image - exception use case' do
          allow(Faraday::UploadIO).to receive(:new).and_raise(StandardError)
          expect(thank_you_service.send(:upload_survey_thank_you_image, migrated_survey)).not_to be_nil
        end

        it 'should not update image if thank you question is not present' do
          expect(thank_you_service.send(:upload_survey_thank_you_image, { 'id' => Time.now.to_i })).to be_nil
        end

        it 'should verify thank you image upload - success case' do
          allow(Faraday::UploadIO).to receive(:new).and_return(upload_io)
          allow(SurveyService).to receive(:call)
          result = { image_url: 'https://test.com/uploaded_image.png' }
          thank_you_question = { 'name' => 'TY_0', 'id' => 'question-456', 'type_info' => { 'meta' => {} } }
          thank_you_question['type_info']['meta'] = result
          allow(SurveyService).to receive(:call)
          .with(action: :survey_question_upload_image, params: { survey_id: migrated_survey['id'], question_id: 'question-456', image_file: upload_io })
          .and_return(result)
          allow(SurveyService).to receive(:call)
          .with(action: :survey_question_update, params: { survey_id: migrated_survey['id'], question_id: 'question-456', question: thank_you_question })
          .and_return(true)
          expect(thank_you_service.send(:upload_survey_thank_you_image, migrated_survey)).to be_truthy
        end

        it 'should verify thank you image upload - failure case' do
          allow(Faraday::UploadIO).to receive(:new).and_return(upload_io)
          allow(SurveyService).to receive(:call)
          .with(action: :survey_question_upload_image, params: { survey_id: migrated_survey['id'], question_id: 'question-456', image_file: upload_io })
          .and_return({ success: 'false' })
          expect(thank_you_service.send(:upload_survey_thank_you_image, migrated_survey)).to be_nil
        end
      end
    end

    private

    def proxy_obj(status:, body: nil)
      Faraday::Response.new(status: status, body: body)
    end
  end
end
