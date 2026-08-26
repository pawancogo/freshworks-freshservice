# frozen_string_literal: true

require 'rails_helper'

module Csat
  RSpec.describe SurveyMigrationWorker, type: :worker do
    include SurveysTestHelper
    describe '#perform' do
      let(:survey) { create_v4_survey }
      let(:args) { { survey_id: survey.id, workspace_id: survey.workspace.id } }
      let(:user) { User.first }

      context 'destroy' do
        it 'should verify when survey is deleted and migrated info is not present' do
          args[:action] = 'destroy'
          expect(described_class.new.perform(args)).to be_nil
        end

        it 'should verify when survey is deleted and migrated info is present' do
          args[:action] = 'destroy'
          args[:migrated_info] = { survey_id: Time.now.to_i, survey_trigger_id: Time.now.to_i }
          expect(SurveyService).to receive(:call).with(action: :delete, params: { survey_id: args[:migrated_info][:survey_id], workspace_id: survey.workspace.id })
          subject = described_class.new
          allow(subject).to receive(:update_survey_migration_sync).and_return(true)
          subject.perform(args)
        end

        it 'should verify when survey is deleted and migrated info is present and survey serv delete is success' do
          args[:action] = 'destroy'
          args[:migrated_info] = { survey_id: Time.now.to_i, survey_trigger_id: Time.now.to_i }
          allow_any_instance_of(Proxy).to receive(:call).and_return(Struct.new(:status).new(200))
          subject = described_class.new
          allow(subject).to receive(:update_survey_migration_sync).and_return(true)
          subject.perform(args)
        end

        it 'should verify when survey is deleted and migrated info is present and survey serv delete is failed' do
          args[:action] = 'destroy'
          args[:migrated_info] = { survey_id: Time.now.to_i }
          allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 400, body: {}))
          described_class.new.perform(args)
        end

        it 'should verify when survey is deleted and migrated info is present with survey trigger id' do
          args[:action] = 'destroy'
          args[:survey_id] = Time.now.to_i
          survey_trigger = FactoryBot.create(
              :csat_survey_trigger,
              account: account,
              workspace: Workspace.current,
              user: user
            )
          args[:migrated_info] = { survey_trigger_id: survey_trigger.id }
          allow_any_instance_of(Proxy).to receive(:call).and_return(OpenStruct.new(status: 400, body: {}))
          described_class.new.perform(args)
          expect { survey_trigger.reload }.to raise_error(ActiveRecord::RecordNotFound)
        end
      end

      context 'create / update' do
        it 'should verify when survey is created - migrate survey method is triggered' do
          subject = described_class.new
          expect(subject).to receive(:migrate_csat_survey).with(survey, nil)
          subject.perform(args)
        end

        it 'should verify when survey is created - migrate survey method is not triggered - if invalid workspace is sent' do
          subject = described_class.new
          current_action = 'create'
          args[:action] = current_action
          args[:workspace_id] = Time.now.to_i
          expect(subject).not_to receive(:migrate_csat_survey)
          subject.perform(args)
        end

        it 'should verify when survey is created - migrate survey method is not triggered - if invalid survey is sent' do
          subject = described_class.new
          current_action = 'create'
          args[:action] = current_action
          args[:survey_id] = Time.now.to_i
          expect(subject).not_to receive(:migrate_csat_survey)
          subject.perform(args)
        end
      end
    end
  end
end
