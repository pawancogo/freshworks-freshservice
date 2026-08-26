# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::Survey do
  include SurveysHelper
  include ResyncHelper

  describe '#sync' do

    before do
      @survey = create_dummy_survey({user_id: 1})
      @survey_question = create_survey_question({survey_id: @survey.id})
      @survey_question_choice_first = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question.id, position: 1})
    end
    it_should_behave_like :Resync_models do
      let(:payload_type) { 'survey_sync' }
      let(:entity) { @survey }
    end

    it_should_behave_like :Resync_models do
      let(:payload_type) { 'survey_question_sync' }
      let(:entity) { @survey_question }
    end

    it_should_behave_like :Resync_models do
      let(:payload_type) { 'survey_question_choices_sync' }
      let(:entity) { @survey_question_choice_first }
    end

    it 'should push data to central and sync status should be completed using id' do
      job_id = 'survey-123a-321b'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'survey'}).persist
      expect_any_instance_of(Survey).to receive(:collect_properties_v2).with({payload_type: 'survey_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(Survey).to receive(:push_to_central_v2).once
      expect_any_instance_of(SurveyQuestion).to receive(:collect_properties_v2).with({payload_type: 'survey_question_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(SurveyQuestion).to receive(:push_to_central_v2).once
      expect_any_instance_of(SurveyQuestionChoice).to receive(:collect_properties_v2).with({payload_type: 'survey_question_choices_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(SurveyQuestionChoice).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'survey', meta: 'testing_meta', id: [@survey.id], pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.records_processed).to eq(1)
      expect(sync_status&.last_model_id).to eq(@survey.id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = 'survey-123a-321c'
      update_time(@survey)
      update_time(@survey_question)
      update_time(@survey_question_choice_first)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'survey'}).persist
      expect_any_instance_of(Survey).to receive(:collect_properties_v2).with({payload_type: 'survey_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Survey).to receive(:push_to_central_v2).at_least(:once)
      expect_any_instance_of(SurveyQuestion).to receive(:collect_properties_v2).with({payload_type: 'survey_question_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(SurveyQuestion).to receive(:push_to_central_v2).at_least(:once)
      expect_any_instance_of(SurveyQuestionChoice).to receive(:collect_properties_v2).with({payload_type: 'survey_question_choices_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(SurveyQuestionChoice).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'survey', meta: 'testing_meta', created_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = 'survey-123a-321d'
      update_time(@survey)
      update_time(@survey_question)
      update_time(@survey_question_choice_first)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'survey'}).persist
      expect_any_instance_of(Survey).to receive(:collect_properties_v2).with({payload_type: 'survey_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(Survey).to receive(:push_to_central_v2).at_least(:once)
      expect_any_instance_of(SurveyQuestion).to receive(:collect_properties_v2).with({payload_type: 'survey_question_sync', meta: 'testing_meta', re_sync: true}).once
      expect_any_instance_of(SurveyQuestion).to receive(:push_to_central_v2).at_least(:once)
      expect_any_instance_of(SurveyQuestionChoice).to receive(:collect_properties_v2).with({payload_type: 'survey_question_choices_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      expect_any_instance_of(SurveyQuestionChoice).to receive(:push_to_central_v2).at_least(:once)
      params = {job_id: job_id, model: 'survey', meta: 'testing_meta', updated_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('COMPLETED')
    end

    it 'should change sync status to error if sync failed' do
      job_id = 'survey-123a-321e'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'survey'}).persist
      dummy_id = Faker::Number.digit
      params = {job_id: job_id, model: 'survey', meta: 'testing_meta', id: [dummy_id], pipeline: 'central'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end
  end
end
