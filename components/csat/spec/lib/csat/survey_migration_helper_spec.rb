# frozen_string_literal: true
require 'rails_helper'

module Csat
  RSpec.describe SurveyMigrationHelper do
    include SurveysTestHelper
    let(:subject) { Class.new.include(described_class) }
    let(:survey) { create_v4_survey }
    let(:current_action) { 'create' }

    it 'should verify - survey create, successfully migrated to survey serv' do
      question = survey.survey_questions.first
      choice = question.survey_question_choices.first
      choice.emoticon = 201
      choice.save(validate: false)
      survey_id = Time.now.to_i
      allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 201, body: { 'id' => survey_id }))
      allow_any_instance_of(subject).to receive(:upload_logo_thankyou_image).and_return(true)
      allow_any_instance_of(subject).to receive(:update_created_and_updated_at).and_return(true)
      subject.new.send(:migrate_csat_survey, survey)
      expect(survey.config[:survey_migrated_info][:survey_id]).to be_present
    end

    it 'should verify - survey create - draft state, successfully migrated to survey serv' do
      survey = create_survey
      survey_id = Time.now.to_i
      allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 201, body: { 'id' => survey_id }))
      allow_any_instance_of(subject).to receive(:upload_logo_thankyou_image).and_return(true)
      allow_any_instance_of(subject).to receive(:update_created_and_updated_at).and_return(true)
      subject.new.send(:migrate_csat_survey, survey)
      expect(survey.config[:survey_migrated_info][:survey_id]).to be_present
    end

    it 'should verify - survey create - draft state - when thanks msg is not present, successfully migrated to survey serv' do
      survey = create_survey
      survey.config[:thanks_msg] = nil
      survey.save(validate: false)
      survey_id = Time.now.to_i
      allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 201, body: { 'id' => survey_id }))
      allow_any_instance_of(subject).to receive(:upload_logo_thankyou_image).and_return(true)
      allow_any_instance_of(subject).to receive(:update_created_and_updated_at).and_return(true)
      subject.new.send(:migrate_csat_survey, survey)
      expect(survey.config[:survey_migrated_info][:survey_id]).to be_present
    end

    it 'should verify - survey create, successfully migrated to survey serv with active disabled' do
      survey_id = Time.now.to_i
      survey.active = 0
      survey.save(validate: false)
      allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 201, body: { 'id' => survey_id }))
      allow_any_instance_of(subject).to receive(:upload_logo_thankyou_image).and_return(true)
      allow_any_instance_of(subject).to receive(:update_created_and_updated_at).and_return(true)
      subject.new.send(:migrate_csat_survey, survey)
      expect(survey.config[:survey_migrated_info][:survey_id]).to be_present
    end

    it 'should verify - survey create, successfully migrated to survey serv with active disabled when survey question has emoticon with question choice has 2' do
      survey_id = Time.now.to_i
      survey.active = 0
      question = survey.survey_questions.first
      question.question_properties = 7
      question.save(validate: false)
      survey.save(validate: false)
      allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 201, body: { 'id' => survey_id }))
      allow_any_instance_of(subject).to receive(:upload_logo_thankyou_image).and_return(true)
      allow_any_instance_of(subject).to receive(:update_created_and_updated_at).and_return(true)
      subject.new.send(:migrate_csat_survey, survey)
      expect(survey.config[:survey_migrated_info][:survey_id]).to be_present
    end

    it 'should verify - survey create, successfully migrated to survey serv when rule data is present with hide/show' do
      survey.config[:rule_data] = [
        { 'condition' => ([{ name: survey.survey_questions[0]&.id.to_s, operator: 1, value: survey.survey_questions[0]&.survey_question_choices[0]&.id.to_s }]), action: ([{ name: 3, value: survey.survey_questions[1]&.id.to_s }]) },
        { 'condition' => ([{ name: survey.survey_questions[0]&.id.to_s, operator: 3, value: [survey.survey_questions[0]&.survey_question_choices[0]&.id.to_s] }]), action: ([{ name: 1, value: survey.survey_questions[0]&.id.to_s }]) },
        { 'condition' => ([{ name: survey.survey_questions[0]&.id.to_s, operator: 5 }]), action: ([{ name: 3, value: survey.survey_questions[0]&.id.to_s }]) },
        { 'condition' => ([{ name: survey.survey_questions[0]&.id.to_s, operator: 5 }]), action: ([{ name: 4, value: survey.survey_questions[0]&.id.to_s }]) },
        { 'condition' => ([{ name: survey.survey_questions[1]&.id.to_s, operator: 5 }]), action: ([{ name: 4, value: survey.survey_questions[0]&.id.to_s }]) }
      ]
      survey_id = Time.now.to_i
      survey.active = 0
      question = survey.survey_questions.first
      question.question_properties = 7
      question.save(validate: false)
      survey.save(validate: false)
      allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 201, body: { 'id' => survey_id }))
      allow_any_instance_of(subject).to receive(:upload_logo_thankyou_image).and_return(true)
      allow_any_instance_of(subject).to receive(:update_created_and_updated_at).and_return(true)
      subject.new.send(:migrate_csat_survey, survey)
      expect(survey.config[:survey_migrated_info][:survey_id]).to be_present
    end

    it 'should verify - survey create, successfully migrated to survey serv with active disabled when survey question has emoticon with question choice greater than 2 - descending' do
      survey_id = Time.now.to_i
      survey.active = 0
      survey.config[:rule_data] = [
        { 'condition' => ([{ name: survey.survey_questions[0]&.id.to_s, operator: 1, value: survey.survey_questions[0]&.survey_question_choices[0]&.id.to_s }]), action: ([{ name: 3, value: survey.survey_questions[1]&.id.to_s }]) },
        { 'condition' => ([{ name: survey.survey_questions[0]&.id.to_s, operator: 1, value: survey.survey_questions[0]&.survey_question_choices[0]&.id.to_s }]), action: ([{ name: 1, value: survey.survey_questions[0]&.id.to_s }]) },
        { 'condition' => ([{ name: survey.survey_questions[0]&.id.to_s, operator: 5 }]), action: ([{ name: 3, value: survey.survey_questions[0]&.id.to_s }]) }
      ]
      question = survey.survey_questions.first
      question.question_properties = 7
      choice = question.survey_question_choices.first
      choice.emoticon = 201
      choice.save(validate: false)
      question.survey_question_choices.create(survey_question_choice_params_v4)
      choice = question.survey_question_choices.last
      choice.emoticon = 201
      choice.save(validate: false)
      question.save(validate: false)
      survey.save(validate: false)
      allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 201, body: { 'id' => survey_id }))
      allow_any_instance_of(subject).to receive(:upload_logo_thankyou_image).and_return(true)
      allow_any_instance_of(subject).to receive(:update_created_and_updated_at).and_return(true)
      subject.new.send(:migrate_csat_survey, survey)
      expect(survey.config[:survey_migrated_info][:survey_id]).to be_present
    end

    it 'should verify - survey create, successfully migrated to survey serv with active disabled when survey question has emoticon with question choice greater than 2' do
      survey_id = Time.now.to_i
      survey.active = 0
      question = survey.survey_questions.first
      question.question_properties = 7
      question.survey_question_choices.create(survey_question_choice_params_v4)
      question.save(validate: false)
      survey.save(validate: false)
      allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 201, body: { 'id' => survey_id }))
      allow_any_instance_of(subject).to receive(:upload_logo_thankyou_image).and_return(true)
      allow_any_instance_of(subject).to receive(:update_created_and_updated_at).and_return(true)
      subject.new.send(:migrate_csat_survey, survey)
      expect(survey.config[:survey_migrated_info][:survey_id]).to be_present
    end

    it 'should verify - survey create, successfully migrated to survey serv with active disabled when survey question has emoticon with question choice greater than 2 without score' do
      survey_id = Time.now.to_i
      survey.active = 0
      question = survey.survey_questions.first
      question.question_properties = 7
      question.question_type = 1
      question.survey_question_choices.create(survey_question_choice_params_v4)
      question.save(validate: false)
      allow_any_instance_of(SurveyQuestion).to receive(:score).and_return(false)
      survey.save(validate: false)
      allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 201, body: { 'id' => survey_id }))
      allow_any_instance_of(subject).to receive(:upload_logo_thankyou_image).and_return(true)
      allow_any_instance_of(subject).to receive(:update_created_and_updated_at).and_return(true)
      subject.new.send(:migrate_csat_survey, survey)
      expect(survey.config[:survey_migrated_info][:survey_id]).to be_present
    end

    it 'should verify - survey create - failed to migrate to survey serv' do
      allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 400, body: {}))
      allow_any_instance_of(subject).to receive(:upload_logo_thankyou_image).and_return(true)
      allow_any_instance_of(subject).to receive(:update_created_and_updated_at).and_return(true)
      subject.new.send(:migrate_csat_survey, survey)
      expect(survey.config.dig(:survey_migrated_info, :survey_id)).to be_nil
    end

    it 'should verify - survey update, successfully migrated to survey serv' do
      survey = create_v4_survey_rating_widget
      question = survey.survey_questions.first
      question.survey_question_choices.create(survey_question_choice_params_v4)
      choice = question.survey_question_choices.second
      choice.emoticon = nil
      choice.save(validate: false)
      survey.active = 0
      survey.save(validate: false)
      allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 201, body: { 'id' => Time.now.to_i }))
      allow_any_instance_of(subject).to receive(:upload_logo_thankyou_image).and_return(true)
      allow_any_instance_of(subject).to receive(:update_created_and_updated_at).and_return(true)
      allow_any_instance_of(subject).to receive(:migrate_csat_survey_trigger).and_return(true)
      subject.new.send(:migrate_csat_survey, survey)
      expect(survey.config[:survey_migrated_info][:survey_id]).to be_present
    end

    context 'update_created_and_updated_at' do
      it 'should verify created_at and updated_at - failure' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 400, body: {}))
        expect(SurveyService).to receive(:call).once.and_call_original
        subject.new.send(:update_created_and_updated_at, survey, Time.now.to_i)
      end

      it 'should verify created_at and updated_at - success' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 200, body: { 'id' => Time.now.to_i }))
        expect(SurveyService).to receive(:call).once.and_call_original
        expect(SurveySandboxService).to receive(:call).once.and_call_original
        subject.new.send(:update_created_and_updated_at, survey, Time.now.to_i)
      end

      it 'should verify created_at and updated_at - success when survey is not active' do
        survey.active = false
        survey.save(validate: false)
        allow_any_instance_of(Proxy).to receive(:call) do |_instance|
          @call_count ||= 0
          @call_count += 1
          status = (@call_count == 2) ? 202 : 200
          OpenStruct.new(status: status, body: { 'id' => Time.now.to_i, 'meta' => { 'product_meta' => { 'migration_sync' => true }}})
        end
        expect(SurveyService).to receive(:call).once.and_call_original
        expect(SurveySandboxService).to receive(:call).twice.and_call_original
        subject.new.send(:update_created_and_updated_at, survey, Time.now.to_i)
      end
    end

    context 'upload_logo_thankyou_image' do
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

      after(:each) do
        File.delete(response_target) if File.exist?(response_target.to_s)
      end

      it 'should verify thank you msg upload - failure' do
        allow(File).to receive(:delete).and_return(true)
        allow_any_instance_of(subject).to receive(:upload_survey_images).and_return(true)
        expect(subject.new.send(:upload_logo_thankyou_image, { 'id' => Time.now.to_i }, survey)).to be_nil
      end

      it 'should verify thank you msg upload - failure with exception' do
        allow(File).to receive(:delete).and_return(true)
        allow_any_instance_of(subject).to receive(:upload_survey_images).and_raise(StandardError)
        expect(subject.new.send(:upload_logo_thankyou_image, { 'id' => Time.now.to_i }, survey)).not_to be_nil
      end

      it 'should verify thank you msg upload - exception' do
        allow(File).to receive(:delete).and_return(false)
        FileUtils.mkdir_p(File.dirname(response_target))
        File.write(response_target, 'dummy content')
        allow_any_instance_of(subject).to receive(:upload_survey_images).and_return(true)
        allow(survey).to receive(:thanks_img).and_return(thanks_img)
        survey.config[:thanks_img] = 1
        survey.save(validate: false)
        subject.new.send(:upload_logo_thankyou_image, { 'id' => Time.now.to_i }, survey)
        expect(File.exist?(response_target)).to be_truthy
      end

      it 'should verify thank you msg upload - question data is empty' do
        allow(File).to receive(:delete).and_return(true)
        allow_any_instance_of(subject).to receive(:upload_survey_images).and_return(true)
        allow(survey).to receive(:thanks_img).and_return(thanks_img)
        survey.config[:thanks_img] = 1
        survey.save(validate: false)
        allow(CloudAdapter::Storage).to receive(:download_object_to_disk).and_return(true)
        expect(subject.new.send(:upload_logo_thankyou_image, { 'id' => Time.now.to_i }, survey)).to be_nil
      end

      it 'should verify thank you msg upload - success when image upload' do
        allow(File).to receive(:delete).and_return(true)
        FileUtils.mkdir_p(File.dirname(response_target))
        allow_any_instance_of(subject).to receive(:upload_survey_images).and_return(true)
        allow(survey).to receive(:thanks_img).and_return(thanks_img)
        survey.config[:thanks_img] = 1
        survey.save(validate: false)
        allow(CloudAdapter::Storage).to receive(:download_object_to_disk).and_return(true)
        result = { image_url: 'https://test.com/uploaded_image.png' }
        thank_you_question = { 'name' => 'TY_0', 'id' => 'question-456', 'type_info' => { 'meta' => {} } }
        thank_you_question['type_info']['meta'] = result
        allow(Faraday::UploadIO).to receive(:new).and_return(upload_io)
        allow(SurveyService).to receive(:call)
        .with(action: :survey_question_upload_image, params: { survey_id: migrated_survey['id'], question_id: 'question-456', image_file: upload_io })
        .and_return(result)
        allow(SurveyService).to receive(:call)
        .with(action: :survey_question_update, params: { survey_id: migrated_survey['id'], question_id: 'question-456', question: thank_you_question })
        .and_return(true)
        expect(subject.new.send(:upload_logo_thankyou_image, migrated_survey, survey)).to be_truthy
      end

      it 'should verify thank you msg upload - falure when image upload' do
        allow(File).to receive(:delete).and_return(true)
        FileUtils.mkdir_p(File.dirname(response_target)) # Ensure directory exists
        File.write(response_target, 'dummy content')
        allow_any_instance_of(subject).to receive(:upload_survey_images).and_return(true)
        allow(survey).to receive(:thanks_img).and_return(thanks_img)
        survey.config[:thanks_img] = 1
        survey.save(validate: false)
        allow(CloudAdapter::Storage).to receive(:download_object_to_disk).and_return(true)
        allow(Faraday::UploadIO).to receive(:new).and_return(upload_io)
        allow(SurveyService).to receive(:call)
        .with(action: :survey_question_upload_image, params: { survey_id: migrated_survey['id'], question_id: 'question-456', image_file: upload_io })
        .and_return({ success: 'false' })
        expect(subject.new.send(:upload_logo_thankyou_image, migrated_survey, survey)).to be_nil
        expect(File.exist?(response_target)).to be_truthy
      end
    end

    context 'update_survey_migration_sync' do
      it 'should verify migration sync is not set in survey' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 400, body: { 'id' => Time.now.to_i, 'meta' => { 'product_meta' => { 'migration_sync' => true }}}))
        expect(SurveyService).to receive(:call).once.and_call_original
        expect(SurveySandboxService).not_to receive(:call)
        subject.new.send(:update_survey_migration_sync, Time.now.to_i, Time.now.to_i)
      end

      it 'should verify migration sync is set in survey' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 200, body: { 'id' => Time.now.to_i, 'meta' => { 'product_meta' => { 'migration_sync' => true }}}))
        expect(SurveyService).to receive(:call).once.and_call_original
        expect(SurveySandboxService).to receive(:call).once.and_call_original
        subject.new.send(:update_survey_migration_sync, Time.now.to_i, Time.now.to_i)
      end

      it 'should verify migration sync is set in survey if product meta is not set' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 200, body: { 'id' => Time.now.to_i, 'meta' => {} }))
        expect(SurveyService).to receive(:call).once.and_call_original
        expect(SurveySandboxService).to receive(:call).once.and_call_original
        subject.new.send(:update_survey_migration_sync, Time.now.to_i, Time.now.to_i)
      end
    end
  end
end
