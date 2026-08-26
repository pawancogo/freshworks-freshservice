# frozen_string_literal: true

require 'rails_helper'
require 'helpers/payloads/csat/payload_helper'

module Csat
  RSpec.describe SurveyConsumer, type: :consumer do

    include ::Payloads::Csat::PayloadHelper
    include TicketHelper
    include SurveysHelper

    before_all do
      Karafka::App.routes.clear
      Karafka::App.routes.draw do
        topic 'random-dev-default-topic-survey' do
          consumer Csat::SurveyConsumer
        end
      end
      @agent.make_current
    end

    after(:all) do
      # Clear the routes after all tests complete
      Karafka::App.routes.clear
    end

    before do
      account.make_current
      allow(Account).to receive(:find_by).with(id: '1').and_return(account)
      allow(account).to receive(:make_current).and_call_original
      allow_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:valid_stack?).and_return(true)
      allow(account).to receive(:csat_survey_serv?).and_return(true)
      allow(account).to receive(:itsm_csat_survey_sandbox?).and_return(true)
      allow(account).to receive(:instance_management?).and_return(true)
      allow(account).to receive(:instance_management_enabled?).and_return(true)
      allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
      allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:can_populate_configuration?).and_return(true)
    end

    describe '#survey_consume' do
      subject(:consumer) { karafka.consumer_for('random-dev-default-topic-survey') }
      let(:account) { Account.find_by(id: 1) }

      before(:each) do
        allow(Rails.env).to receive(:staging?).and_return(true)
        allow(account).to receive(:csat_survey_serv?).and_return(true)
      end

      it 'should delete all the associated triggers' do
        survey_id = Faker::Lorem.word
        FactoryBot.create(:csat_survey_trigger, survey_id: survey_id, account_id: account.id)
        survey_payload = survey_deleted.tap do |hsh|
          hsh['data']['payload']['survey_id'] = survey_id
        end
        karafka.produce(survey_payload.to_json)
        consumer.consume
        triggers = account.survey_triggers.where(survey_id: survey_id)
        expect(triggers).to be_empty
      end

      it 'should not delete trigger if flag is disabled' do
        allow(account).to receive(:csat_survey_serv?).and_return(false)
        survey_id = Faker::Lorem.word
        FactoryBot.create(:csat_survey_trigger, survey_id: survey_id, account_id: account.id)
        survey_payload = survey_deleted.tap do |hsh|
          hsh['data']['payload']['survey_id'] = survey_id
        end
        karafka.produce(survey_payload.to_json)
        consumer.consume
        triggers = account.survey_triggers.where(survey_id: survey_id)
        expect(triggers.empty?).to eq(false)
      end

      it 'should not update trigger when prev survey data is nil' do
        trigger = FactoryBot.create(:csat_survey_trigger, account_id: account.id, workspace_id: '2')
        survey_payload = survey_updated.tap do |hsh|
          hsh['data']['payload']['prev_survey_data'] = nil
          hsh['data']['payload']['survey']['workspace_id'] = '3'
        end
        karafka.produce(survey_payload.to_json)
        consumer.consume
        trigger.reload
        expect(trigger.workspace_id).to eq(2)
      end

      it 'should not delete trigger if payload_type is not matching' do
        allow(account).to receive(:csat_survey_serv?).and_return(false)
        survey_id = Faker::Lorem.word
        FactoryBot.create(:csat_survey_trigger, survey_id: survey_id, account_id: account.id)
        survey_payload = survey_deleted.tap do |hsh|
          hsh['data']['payload']['survey_id'] = survey_id
          hsh['data']['payload']['payload_type'] = Faker::Number.number(digits: 5)
        end
        karafka.produce(survey_payload.to_json)
        consumer.consume
        triggers = account.survey_triggers.where(survey_id: survey_id)
        expect(triggers.empty?).to eq(false)
      end

      it 'should remove product meta in migrated survey template' do
        survey_id = Faker::Lorem.word
        survey_payload = survey_created.tap do |hsh|
          hsh['data']['payload']['survey_id'] = survey_id
          hsh['data']['payload']['survey']['updated_by'] = @agent.id
          hsh['data']['payload']['survey']['is_template'] = true
          hsh['data']['payload']['survey']['meta']['product_meta'] = { 'survey_id' => Time.now.to_i }
        end
        karafka.produce(survey_payload.to_json)
        allow_any_instance_of(::Csat::Proxy).to receive(:call).and_return(OpenStruct.new(status: 200, body: { 'id' => Time.now.to_i, 'meta' => {} }))
        expect(::Csat::SurveySandboxService).to receive(:call).once.and_call_original
        consumer.consume
      end

      it 'should not remove product meta in migrated survey - when survey is not template' do
        survey_id = Faker::Lorem.word
        survey_payload = survey_created.tap do |hsh|
          hsh['data']['payload']['survey_id'] = survey_id
          hsh['data']['payload']['survey']['updated_by'] = @agent.id
          hsh['data']['payload']['survey']['is_template'] = false
          hsh['data']['payload']['survey']['meta']['product_meta'] = { 'survey_id' => Time.now.to_i }
        end
        karafka.produce(survey_payload.to_json)
        expect_any_instance_of(::Csat::SurveySandboxService).not_to receive(:call)
        consumer.consume
      end

      it 'should not remove product meta in survey - when survey is not migrated' do
        survey_id = Faker::Lorem.word
        survey_payload = survey_created.tap do |hsh|
          hsh['data']['payload']['survey_id'] = survey_id
          hsh['data']['payload']['survey']['updated_by'] = @agent.id
          hsh['data']['payload']['survey']['is_template'] = true
          hsh['data']['payload']['survey']['meta']['product_meta'] = {}
        end
        karafka.produce(survey_payload.to_json)
        expect_any_instance_of(::Csat::SurveySandboxService).not_to receive(:call)
        consumer.consume
      end

      it 'should remove product meta in survey - when survey is migrated' do
        survey_id = Faker::Lorem.word
        survey_payload = survey_created.tap do |hsh|
          hsh['data']['payload']['survey_id'] = survey_id
          hsh['data']['payload']['survey']['updated_by'] = @agent.id
          hsh['data']['payload']['survey']['is_template'] = true
          hsh['data']['payload']['survey']['meta']['product_meta'] = { 'survey_id' => Time.now.to_i }
          hsh['data']['payload']['survey']['question_details'] = nil
        end
        karafka.produce(survey_payload.to_json)
        allow_any_instance_of(::Csat::Proxy).to receive(:call).and_return(OpenStruct.new(status: 200, body: { 'id' => Time.now.to_i, 'meta' => {} }))
        expect(::Csat::SurveySandboxService).to receive(:call).once.and_call_original
        consumer.consume
      end

      it 'should create survey instance configuration when survey is created (instance_management_enabled)' do
        survey_id = Faker::Lorem.word
        survey_payload = survey_created.tap do |hsh|
          hsh['data']['payload']['survey_id'] = survey_id
          hsh['data']['payload']['survey']['updated_by'] = @agent.id
        end
        karafka.produce(survey_payload.to_json)
        consumer.consume
        instance_configurations = account.instance_configurations.where(entity_id: survey_id, entity_type: 'Dynamic::Csat::Survey')
        expect(instance_configurations.count).to be(1)
        expect(instance_configurations.first.updated_by).to be(@agent.id)
      end

      it 'should not create survey instance configuration when survey is created (instance_management_disabled)' do
        allow(account).to receive(:csat_survey_serv?).and_return(true)
        allow(account).to receive(:itsm_csat_survey_sandbox?).and_return(true)
        allow(account).to receive(:instance_management_enabled?).and_return(false)
        allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(false)
        allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:can_populate_configuration?).and_return(false)
        survey_id = Faker::Lorem.word
        survey_payload = survey_created.tap do |hsh|
          hsh['data']['payload']['survey_id'] = survey_id
        end
        karafka.produce(survey_payload.to_json)
        consumer.consume
        instance_configurations = account.instance_configurations.where(entity_id: survey_id, entity_type: 'Dynamic::Csat::Survey')
        expect(instance_configurations.count).to be(0)
      end
      it 'should delete survey instance configuration when survey is deleted' do
        survey_id = Faker::Lorem.word
        survey_payload = survey_deleted.tap do |hsh|
          hsh['data']['payload']['survey_id'] = survey_id
        end
        survey = Dynamic::Csat::Survey.new(id: survey_id, config: survey_payload['data']['payload']['survey'])
        survey.populate_configuration
        instance_configurations = account.instance_configurations.where(entity_id: survey_id, entity_type: 'Dynamic::Csat::Survey')
        expect(instance_configurations.count).to be(1)

        karafka.produce(survey_payload.to_json)
        consumer.consume

        expect(instance_configurations.count).to be(0)
      end

      it 'should update survey instance configuration when survey is updated' do
        survey_id = Faker::Lorem.word
        survey_payload = survey_updated.tap do |hsh|
          hsh['data']['payload']['survey_id'] = survey_id
          hsh['data']['payload']['updated_by'] = @agent.id
          hsh['data']['payload']['survey']['updated_by'] = @agent.id
        end

        survey = Dynamic::Csat::Survey.new(id: survey_id, config: survey_payload['data']['payload']['survey'])
        survey.populate_configuration
        instance_configuration = account.instance_configurations.where(entity_id: survey_id, entity_type: 'Dynamic::Csat::Survey').first
        instance_configuration.updated_at -= 1.day
        instance_configuration.save!

        old_updated_at = instance_configuration.updated_at

        karafka.produce(survey_payload.to_json)
        consumer.consume

        instance_configuration.reload
        expect(instance_configuration).to be_truthy
        expect(instance_configuration.updated_by).to be(@agent.id)
        expect(instance_configuration.updated_at).to be > old_updated_at
      end

      it 'should delete old survey instance configuration when workspace_id is updated' do
        old_workspace_id = '2'
        old_workspace_api_name = Account.current.workspaces_from_cache_by_display_ids[old_workspace_id.to_i].entity_api_name

        new_workspace_id = '1'
        new_workspace_api_name = Account.current.workspaces_from_cache_by_display_ids[new_workspace_id.to_i].entity_api_name

        survey_id = Faker::Lorem.word
        survey_payload = survey_updated.tap do |hsh|
          hsh['data']['payload']['survey_id'] = survey_id
          hsh['data']['payload']['updated_by'] = @agent.id
          hsh['data']['payload']['survey']['workspace_id'] = new_workspace_id
          hsh['data']['payload']['prev_survey_data']['workspace_id'] = old_workspace_id
        end

        survey = Dynamic::Csat::Survey.new(id: survey_id, config: survey_payload['data']['payload']['prev_survey_data'])
        survey.populate_configuration
        expect(account.instance_configurations.where(entity_id: survey_id, entity_type: 'Dynamic::Csat::Survey', workspace_api_name: old_workspace_api_name).exists?).to be_truthy

        karafka.produce(survey_payload.to_json)
        consumer.consume

        expect(account.instance_configurations.where(entity_id: survey_id, entity_type: 'Dynamic::Csat::Survey', workspace_api_name: old_workspace_api_name).exists?).to be_falsey
        expect(account.instance_configurations.where(entity_id: survey_id, entity_type: 'Dynamic::Csat::Survey', workspace_api_name: new_workspace_api_name).exists?).to be_truthy
      end

      it 'should update survey instance configuration when survey language is enabled' do
        survey_id = Faker::Lorem.word
        survey_payload = survey_language_enable.tap do |hsh|
          hsh['data']['payload']['survey_id'] = survey_id
          hsh['data']['payload']['name'] = 'test_name'
          hsh['data']['payload']['updated_by'] = @agent.id
        end

        survey = Dynamic::Csat::Survey.new(id: survey_id, config: survey_payload['data']['payload'])
        survey.populate_configuration
        instance_configuration = account.instance_configurations.where(entity_id: survey_id, entity_type: 'Dynamic::Csat::Survey').first
        instance_configuration.updated_at -= 1.day
        instance_configuration.save!

        old_updated_at = instance_configuration.updated_at

        karafka.produce(survey_payload.to_json)
        consumer.consume

        instance_configuration.reload
        expect(instance_configuration).to be_truthy
        expect(instance_configuration.updated_by).to be(@agent.id)
        expect(instance_configuration.updated_at).to be > old_updated_at
      end

      it 'should update survey instance configuration when survey language is added' do
        survey_id = Faker::Lorem.word
        survey_payload = survey_language_add.tap do |hsh|
          hsh['data']['payload']['survey_id'] = survey_id
          hsh['data']['payload']['name'] = 'test_name'
          hsh['data']['payload']['updated_by'] = @agent.id
        end

        survey = Dynamic::Csat::Survey.new(id: survey_id, config: survey_payload['data']['payload'])
        survey.populate_configuration
        instance_configurations = account.instance_configurations.where(entity_id: survey_id, entity_type: 'Dynamic::Csat::Survey')
        instance_configuration = instance_configurations.first

        instance_configuration.updated_at -= 1.day
        instance_configuration.save!

        old_updated_at = instance_configuration.updated_at

        karafka.produce(survey_payload.to_json)
        consumer.consume

        instance_configuration.reload
        expect(instance_configuration).to be_truthy
        expect(instance_configuration.updated_by).to be(@agent.id)
        expect(instance_configuration.updated_at).to be > old_updated_at
      end

      it 'should update survey instance configuration when survey language is removed' do
        survey_id = Faker::Lorem.word
        survey_payload = survey_language_remove.tap do |hsh|
          hsh['data']['payload']['survey_id'] = survey_id
          hsh['data']['payload']['name'] = 'test_name'
          hsh['data']['payload']['updated_by'] = @agent.id
        end

        survey = Dynamic::Csat::Survey.new(id: survey_id, config: survey_payload['data']['payload'])
        survey.populate_configuration
        instance_configurations = account.instance_configurations.where(entity_id: survey_id, entity_type: 'Dynamic::Csat::Survey')
        instance_configuration = instance_configurations.first

        instance_configuration.updated_at -= 1.day
        instance_configuration.save!

        old_updated_at = instance_configuration.updated_at

        karafka.produce(survey_payload.to_json)
        consumer.consume

        instance_configuration.reload
        expect(instance_configuration).to be_truthy
        expect(instance_configuration.updated_by).to be(@agent.id)
        expect(instance_configuration.updated_at).to be > old_updated_at
      end

      it 'should update survey instance configuration when survey state is changed' do
        survey_id = Faker::Lorem.word
        survey_payload = survey_state_change.tap do |hsh|
          hsh['data']['payload']['survey_id'] = survey_id
          hsh['data']['payload']['survey']['name'] = 'test_name'
          hsh['data']['payload']['survey']['updated_by'] = @agent.id
        end

        survey = Dynamic::Csat::Survey.new(id: survey_id, config: survey_payload['data']['payload']['survey'])
        survey.populate_configuration
        instance_configurations = account.instance_configurations.where(entity_id: survey_id, entity_type: 'Dynamic::Csat::Survey')
        instance_configuration = instance_configurations.first

        instance_configuration.updated_at -= 1.day
        instance_configuration.save!

        old_updated_at = instance_configuration.updated_at

        karafka.produce(survey_payload.to_json)
        consumer.consume

        instance_configuration.reload
        expect(instance_configuration).to be_truthy
        expect(instance_configuration.updated_by).to be(@agent.id)
        expect(instance_configuration.updated_at).to be > old_updated_at
      end

      it 'should update survey instance configuration when survey language is disabled' do
        survey_id = Faker::Lorem.word
        survey_config = survey_created['data']['payload']['survey']
        survey_config['id'] = survey_id

        survey_payload = survey_language_disable.tap do |hsh|
          hsh['data']['payload']['survey_id'] = survey_id
          hsh['data']['payload']['updated_by'] = @agent.id
          hsh['data']['payload']['name'] = 'test_name'
        end

        allow(account).to receive(:csat_survey_serv?).and_return(true)
        allow(account).to receive(:itsm_csat_survey_sandbox?).and_return(true)
        allow(account).to receive(:instance_management_enabled?).and_return(true)
        allow_any_instance_of(Csat::SurveySandboxService).to receive(:show).and_return({ survey: survey_config })

        survey = Dynamic::Csat::Survey.new(id: survey_id, config: survey_payload['data']['payload'])
        survey.populate_configuration
        instance_configurations = account.instance_configurations.where(entity_id: survey_id, entity_type: 'Dynamic::Csat::Survey')
        instance_configuration = instance_configurations.first

        instance_configuration.updated_at -= 1.day
        instance_configuration.save!

        old_updated_at = instance_configuration.updated_at

        karafka.produce(survey_payload.to_json)
        consumer.consume

        instance_configuration.reload
        expect(instance_configuration).to be_truthy
        expect(instance_configuration.updated_at).to be > old_updated_at
        expect(instance_configuration.updated_by).to be(@agent.id)
      end

      context '# survey_consume state change' do
        it 'should update survey trigger survey state if survey state event changes' do
          survey_id = "#{Faker::Lorem.word}_#{SecureRandom.hex(4)}"
          trigger = FactoryBot.create(:csat_survey_trigger, survey_id: survey_id, account_id: account.id)
          survey_payload = survey_state_change.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['survey']['name'] = 'test_name'
          end
          karafka.produce(survey_payload.to_json)
          consumer.consume
          trigger.reload
          expect(trigger.survey_info['state']).to eq(::Csat::Constants::STATUS_PAUSE_SURVEYS)
        end
      end

      context '# survey_consume update change' do
        it 'should update survey trigger survey name if survey name changes' do
          survey_id = "#{Faker::Lorem.word}_#{SecureRandom.hex(4)}"
          previous_survey_name = "prev-survey-name-#{SecureRandom.hex(4)}"
          survey_name = "new-survey-name-#{SecureRandom.hex(4)}"
          trigger = FactoryBot.create(:csat_survey_trigger, survey_id: survey_id, account_id: account.id)
          survey_payload = survey_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['survey']['name'] = survey_name
            hsh['data']['payload']['prev_survey_data']['name'] = previous_survey_name
          end
          karafka.produce(survey_payload.to_json)
          consumer.consume
          trigger.reload
          expect(trigger.survey_info['name']).to eq(survey_name)
        end

        it 'should not update survey trigger survey name changes' do
          survey_id = "#{Faker::Lorem.word}_#{SecureRandom.hex(4)}"
          initial_trigger_name = "stored-before-consume-#{SecureRandom.hex(4)}"
          survey_name = "payload-name-unchanged-#{SecureRandom.hex(4)}"
          trigger = FactoryBot.create(
            :csat_survey_trigger,
            survey_id: survey_id,
            account_id: account.id,
            survey_info: { 'name' => initial_trigger_name, 'state' => 'ACTIVE' }
          )
          survey_payload = survey_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['survey']['name'] = survey_name
            hsh['data']['payload']['prev_survey_data']['name'] = survey_name
          end
          karafka.produce(survey_payload.to_json)
          consumer.consume
          trigger.reload
          expect(trigger.survey_info['name']).to eq(initial_trigger_name)
          expect(trigger.survey_info['name']).not_to eq(survey_name)
        end
      end

      context '# survey_consume response change' do
        let(:ticket) { create_ticket }

        it 'should create survey result if response is received for an ticket' do
          survey_id = Faker::Lorem.word
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['transaction_id'] = ticket.display_id.to_s
            hsh['data']['payload']['external_contact_id'] = ticket.requester_id.to_s
            hsh['data']['payload']['channel'] = ::Csat::Constants::PORTAL_CHANNEL
          end
          expect(BaseRedis).to receive(:with_lock).at_least(:once).and_call_original
          karafka.produce(survey_payload.to_json)
          consumer.consume
          survey_result = ticket.survey_results.last
          expect(survey_result.response_data.keys).to eql([:survey_info, :score_data])
          expect(survey_result.response_data[:survey_info][:survey_id]).to eql(survey_id)
          expect(survey_result.response_data[:survey_info][:response_id]).to eql(survey_payload['data']['payload']['response_id'])
          expect(survey_result.customer_id).to eql(ticket.requester_id)
          expect(survey_result.rating).to eql(SurveyResult::CSAT_NPS_RATING[survey_payload['data']['payload']['detailed_response_score']['scoring_group']])
          expect(ticket.reload.survey_trigger_info.dig(:requester_responded)).to be_truthy
        end

        it 'should not process survey result if migration_sync is true in response payload' do
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['question_answers']['others_meta'] = { 'migration_sync' => true }
          end

          allow_any_instance_of(Karafka::Csat::ResponseUpdateService).to receive(:load_ticket)
          expect_any_instance_of(Karafka::Csat::ResponseUpdateService).not_to receive(:load_ticket)

          karafka.produce(survey_payload.to_json)
          consumer.consume
        end

        it 'should create survey result if response is received for an ticket without rating' do
          survey_id = Faker::Lorem.word
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['transaction_id'] = ticket.display_id.to_s
            hsh['data']['payload']['external_contact_id'] = ticket.requester_id.to_s
            hsh['data']['payload']['detailed_response_score']['scoring_group'] = nil
          end
          karafka.produce(survey_payload.to_json)
          consumer.consume
          survey_result = ticket.survey_results.last
          expect(survey_result.response_data.keys).to eql([:survey_info, :score_data])
          expect(survey_result.response_data[:survey_info][:survey_id]).to eql(survey_id)
          expect(survey_result.response_data[:survey_info][:response_id]).to eql(survey_payload['data']['payload']['response_id'])
          expect(survey_result.customer_id).to eql(ticket.requester_id)
          expect(survey_result.rating).to be_nil
          expect(ticket.reload.survey_trigger_info.dig(:requester_responded)).to be_truthy
        end

        it 'should use update_columns when resync_event is true with response_score' do
          create_csat_survey_result(ticket)
          survey_result = ticket.survey_results.last
          survey_info = survey_result.response_data[:survey_info]
          survey_id = survey_info[:survey_id]
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['transaction_id'] = ticket.display_id.to_s
            hsh['data']['payload']['response_id'] = ticket.survey_results.last.ss_response_id
            hsh['data']['payload']['meta']['resync_event'] = true
          end
          karafka.produce(survey_payload.to_json)
          expect_any_instance_of(SurveyResult).to receive(:update_columns).and_call_original
          consumer.consume
        end

        it 'should not use update_columns when resync_event is true but record is not present' do
          create_csat_survey_result(ticket)
          survey_id = Faker::Lorem.word
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['transaction_id'] = ticket.display_id.to_s
            hsh['data']['payload']['response_id'] = ticket.survey_results.last.ss_response_id
            hsh['data']['payload']['meta']['resync_event'] = true
          end
          karafka.produce(survey_payload.to_json)
          expect_any_instance_of(SurveyResult).not_to receive(:update_columns)
          consumer.consume
        end

        it 'should use update_columns when resync_event is true with rating_group' do
          create_csat_survey_result(ticket)
          survey_result = ticket.survey_results.last
          survey_info = survey_result.response_data[:survey_info]
          survey_id = survey_info[:survey_id]
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['transaction_id'] = ticket.display_id.to_s
            hsh['data']['payload']['response_id'] = ticket.survey_results.last.ss_response_id
            hsh['data']['payload']['meta']['resync_event'] = true
            hsh['data']['payload']['detailed_response_score'] = nil
            hsh['data']['payload']['rating_group'] = 'positive'
          end
          karafka.produce(survey_payload.to_json)
          expect_any_instance_of(SurveyResult).to receive(:update_columns).and_call_original
          consumer.consume
        end

        it 'should not use update_columns when resync_event is true but rating and response_data are unchanged' do
          create_csat_survey_result(ticket)
          survey_result = ticket.survey_results.last
          survey_info = survey_result.response_data[:survey_info]
          survey_id = survey_info[:survey_id]
          existing_rating = SurveyResult::CSAT_NPS_RATING['positive']
          survey_result.update(rating: existing_rating)
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['transaction_id'] = ticket.display_id.to_s
            hsh['data']['payload']['response_id'] = ticket.survey_results.last.ss_response_id
            hsh['data']['payload']['meta']['resync_event'] = true
            hsh['data']['payload']['detailed_response_score'] = nil
            hsh['data']['payload']['rating_group'] = 'positive'
          end
          karafka.produce(survey_payload.to_json)
          expect_any_instance_of(SurveyResult).not_to receive(:update_columns)
          consumer.consume
        end

        it 'should use regular save when resync_event is false' do
          survey_id = Faker::Lorem.word
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['transaction_id'] = ticket.display_id.to_s
            hsh['data']['payload']['external_contact_id'] = ticket.requester_id.to_s
            hsh['data']['payload']['meta']['resync_event'] = false
          end
          karafka.produce(survey_payload.to_json)
          consumer.consume
          survey_result = ticket.survey_results.last
          expect(survey_result).to be_present
          expect(survey_result.response_data.keys).to eql([:survey_info, :score_data])
          expect(survey_result.response_data[:survey_info][:survey_id]).to eql(survey_id)
          expect(survey_result.customer_id).to eql(ticket.requester_id)
        end

        it 'should acquire a Redis lock for portal channel responses (FS-378590)' do
          survey_id = Faker::Lorem.word
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['transaction_id'] = ticket.display_id.to_s
            hsh['data']['payload']['external_contact_id'] = ticket.requester_id.to_s
            hsh['data']['payload']['channel'] = ::Csat::Constants::PORTAL_CHANNEL
          end
          karafka.produce(survey_payload.to_json)
          expect(BaseRedis).to receive(:with_lock).at_least(:once).and_call_original
          consumer.consume
          expect(ticket.survey_results.last).to be_present
        end

        it 'should not acquire a Redis lock for non-portal channel responses' do
          survey_id = Faker::Lorem.word
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['transaction_id'] = ticket.display_id.to_s
            hsh['data']['payload']['external_contact_id'] = ticket.requester_id.to_s
            hsh['data']['payload']['channel'] = 'WEB_APP'
          end
          karafka.produce(survey_payload.to_json)
          expect(BaseRedis).not_to receive(:with_lock)
          consumer.consume
        end

        it 'should update survey result via polling path when Redis lock is already held (FS-378590)' do
          survey_id = Faker::Lorem.word
          response_id = Faker::Lorem.word
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['response_id'] = response_id
            hsh['data']['payload']['transaction_id'] = ticket.display_id.to_s
            hsh['data']['payload']['external_contact_id'] = ticket.requester_id.to_s
            hsh['data']['payload']['channel'] = ::Csat::Constants::PORTAL_CHANNEL
          end
          # locked? returns true once (sleep body executes) then false (loop exits) — covers line 25
          allow(BaseRedis).to receive(:with_lock).and_raise(BaseRedis::LockAcquiredError)
          allow(BaseRedis).to receive(:locked?).and_return(true, false)
          karafka.produce(survey_payload.to_json)
          consumer.consume
          # The polling fallback must still write the survey result
          expect(ticket.survey_results.last).to be_present
        end

        it 'should not create survey result if response is incomplete' do
          survey_id = Faker::Lorem.word
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['transaction_id'] = ticket.display_id.to_s
            hsh['data']['payload']['status'] = 'PARTIAL'
          end
          karafka.produce(survey_payload.to_json)
          consumer.consume
          expect(ticket.survey_results.last).to be_nil
        end

        it 'should create survey result when ticket requester is different' do
          survey_id = Faker::Lorem.word
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['transaction_id'] = ticket.display_id.to_s
          end
          karafka.produce(survey_payload.to_json)
          consumer.consume
          survey_result = ticket.survey_results.last
          expect(survey_result.customer_id).not_to eql(ticket.requester_id)
          expect(ticket.reload.survey_trigger_info.dig(:requester_responded)).to be_nil
        end

        it 'should create survey result when response score is not present' do
          survey_id = Faker::Lorem.word
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['transaction_id'] = ticket.display_id.to_s
            hsh['data']['payload']['detailed_response_score'] = nil
          end
          karafka.produce(survey_payload.to_json)
          consumer.consume
          survey_result = ticket.survey_results.last
          expect(survey_result.response_data.keys).to eql([:survey_info])
          expect(survey_result.response_data[:survey_info][:survey_id]).to eql(survey_id)
          expect(survey_result.response_data[:survey_info][:response_id]).to eql(survey_payload['data']['payload']['response_id'])
          expect(survey_result.rating).not_to be_nil
        end

        it 'should create survey result when response score/nps rating is not present' do
          survey_id = Faker::Lorem.word
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['transaction_id'] = ticket.display_id.to_s
            hsh['data']['payload']['detailed_response_score'] = nil
            hsh['data']['payload']['rating_group'] = nil
            hsh['data']['payload']['nps_rating_group'] = nil
          end
          karafka.produce(survey_payload.to_json)
          consumer.consume
          survey_result = ticket.survey_results.last
          expect(survey_result.response_data.keys).to eql([:survey_info])
          expect(survey_result.response_data[:survey_info][:survey_id]).to eql(survey_id)
          expect(survey_result.response_data[:survey_info][:response_id]).to eql(survey_payload['data']['payload']['response_id'])
          expect(survey_result.rating).to be_nil
        end

        it 'should create survey result when response score/nps rating is present' do
          survey_id = Faker::Lorem.word
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['transaction_id'] = ticket.display_id.to_s
            hsh['data']['payload']['detailed_response_score'] = nil
            hsh['data']['payload']['nps_rating_group'] = 'promoter'
          end
          karafka.produce(survey_payload.to_json)
          consumer.consume
          survey_result = ticket.survey_results.last
          expect(survey_result.response_data.keys).to eql([:survey_info])
          expect(survey_result.response_data[:survey_info][:survey_id]).to eql(survey_id)
          expect(survey_result.response_data[:survey_info][:response_id]).to eql(survey_payload['data']['payload']['response_id'])
          expect(survey_result.rating).to be_present
        end

        it 'should create survey result when response score csat rating is present' do
          survey_id = Faker::Lorem.word
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['transaction_id'] = ticket.display_id.to_s
            hsh['data']['payload']['detailed_response_score'] = nil
            hsh['data']['payload']['csat_rating_group'] = 'positive'
          end
          karafka.produce(survey_payload.to_json)
          consumer.consume
          survey_result = ticket.survey_results.last
          expect(survey_result.response_data.keys).to eql([:survey_info])
          expect(survey_result.response_data[:survey_info][:survey_id]).to eql(survey_id)
          expect(survey_result.response_data[:survey_info][:response_id]).to eql(survey_payload['data']['payload']['response_id'])
          expect(survey_result.rating).to be_present
        end

        it 'should create survey result when response submitted by another agent' do
          survey_id = Faker::Lorem.word
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['transaction_id'] = ticket.display_id.to_s
            hsh['data']['payload']['detailed_response_score'] = nil
            hsh['data']['payload']['transaction_context'] = { note_user_id: @agent.id }
          end
          karafka.produce(survey_payload.to_json)
          consumer.consume
          survey_result = ticket.survey_results.last
          expect(survey_result.response_data.keys).to eql([:survey_info])
          expect(survey_result.response_data[:survey_info][:survey_id]).to eql(survey_id)
          expect(survey_result.response_data[:survey_info][:response_id]).to eql(survey_payload['data']['payload']['response_id'])
          expect(survey_result.agent_id).to eq(@agent.id)
        end

        it 'should update survey result when response is already created for an ticket' do
          create_csat_survey_result(ticket)
          survey_id = Faker::Lorem.word
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['transaction_id'] = ticket.display_id.to_s
            hsh['data']['payload']['response_id'] = ticket.survey_results.last.ss_response_id
          end
          karafka.produce(survey_payload.to_json)
          consumer.consume
          survey_result = ticket.survey_results.last
          expect(survey_result.response_data.keys).to eql([:survey_info, :score_data])
          expect(survey_result.rating).to eql(SurveyResult::CSAT_NPS_RATING[survey_payload['data']['payload']['detailed_response_score']['scoring_group']])
        end

        it 'should update survey result when response is already created from support portal for an ticket' do
          create_csat_survey_result(ticket)
          survey_result = ticket.survey_results.last
          survey_info = survey_result.response_data[:survey_info]
          survey_info.delete(:survey_display_id)
          survey_result.response_data = survey_info
          survey_result.save(validate: false)
          survey_id = survey_info[:survey_id]
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['transaction_id'] = ticket.display_id.to_s
            hsh['data']['payload']['response_id'] = survey_result.ss_response_id
          end
          karafka.produce(survey_payload.to_json)
          consumer.consume
          survey_result.reload
          expect(survey_result.response_data.keys).to eql([:survey_id, :response_id, :product_meta, :ss_answer_present, :survey_info, :score_data])
          expect(survey_result.ss_survey_display_id).to be_present
        end

        it 'should not create survey result when ticket is not present' do
          create_csat_survey_result(ticket)
          invalid_ticket_id = Time.now.to_i
          survey_id = Faker::Lorem.word
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['transaction_id'] = invalid_ticket_id
          end
          karafka.produce(survey_payload.to_json)
          consumer.consume
          expect(@account.survey_results.last.surveyable_id).to eql(ticket.id)
          expect(@account.survey_results.last.surveyable_id).not_to eql(invalid_ticket_id)
        end

        it 'should update survey result and should not make entry in schemaless ticket for archived case' do
          allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
          allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
          ticket_to_archive = create_ticket
          Archive::TicketWorker.new.perform(ticket_to_archive.id)
          create_csat_survey_result(ticket_to_archive)
          survey_id = Faker::Lorem.word
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['transaction_id'] = ticket_to_archive.display_id.to_s
            hsh['data']['payload']['response_id'] = ticket_to_archive.survey_results.last.ss_response_id
          end
          karafka.produce(survey_payload.to_json)
          consumer.consume
          survey_result = ticket_to_archive.survey_results.last
          expect(survey_result.response_data.keys).to eql([:survey_info, :score_data])
          expect(survey_result.rating).to eql(SurveyResult::CSAT_NPS_RATING[survey_payload['data']['payload']['detailed_response_score']['scoring_group']])
          expect(ticket_to_archive.reload.survey_trigger_info).to eq({})
        end

        it 'should create survey result and should not make entry in schemaless ticket for archived case' do
          allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
          allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
          ticket_to_archive = create_ticket
          Archive::TicketWorker.new.perform(ticket_to_archive.id)
          survey_id = Faker::Lorem.word
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['transaction_id'] = ticket_to_archive.display_id.to_s
          end
          karafka.produce(survey_payload.to_json)
          allow(account).to receive_message_chain(:tickets, :find_by).and_return(nil)
          allow(account).to receive_message_chain(:archived_tickets, :from_non_archived_workspaces, :find_by).and_return(ticket_to_archive)
          allow_any_instance_of(SurveyResult).to receive(:surveyable).and_return(ticket_to_archive)
          allow_any_instance_of(SurveyResult).to receive(:customer_id).and_return(ticket_to_archive.requester_id)
          consumer.consume
          survey_result = SurveyResult.last
          expect(survey_result.surveyable_id).to eql(ticket_to_archive.id)
          expect(survey_result.response_data.keys).to eql([:survey_info, :score_data])
          expect(survey_result.rating).to eql(SurveyResult::CSAT_NPS_RATING[survey_payload['data']['payload']['detailed_response_score']['scoring_group']])
          expect(ticket_to_archive.reload.survey_trigger_info).to eq({})
        end

        it 'should not call get_sudo_archived_object when archived entry is not found for survey response' do
          allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
          allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
          ticket_to_archive = create_ticket
          survey_id = Faker::Lorem.word
          survey_payload = response_updated.tap do |hsh|
            hsh['data']['payload']['survey_id'] = survey_id
            hsh['data']['payload']['transaction_id'] = ticket_to_archive.display_id.to_s
          end
          karafka.produce(survey_payload.to_json)
          allow(account).to receive_message_chain(:tickets, :find_by).and_return(nil)
          allow(account).to receive_message_chain(:archived_tickets, :from_non_archived_workspaces, :find_by)
            .with(display_id: ticket_to_archive.display_id.to_s)
            .and_return(nil)
          expect(Helpdesk::Archived::Ticket).not_to receive(:get_sudo_archived_object)
          consumer.consume
        end
      end

      context '#msteam/slack trigger consumer' do
        let(:ticket) { create_ticket }

        it 'should enqueues the ServiceBot notification worker for msteam survey with correct parameters' do
          allow(account).to receive(:msteams_v2_account?).and_return(true)
          survey_payload = teams_trigger.tap do |hsh|
            hsh['data']['payload']['external_contact_id'] = ticket.requester_id.to_s
            hsh['data']['payload']['transaction_id'] = "#{SecureRandom.uuid}__#{ticket.display_id}"
          end
          expected_worker_payload = {
            notification_type: :ticket_survey,
            object_id: ticket.requester_id,
            options: {
              survey_id: '8505da88-a4fd-47c4-8033-f4219ecf47fe',
              survey_link: "https://#{account.host}/survey/fill_survey/c/y6qB5D",
              survey_portal_link: "https://#{account.host}/survey/fill_survey/c/y6qB5D",
              survey_message: "Hi name,\n\nYour feedback matters! Please take a moment to rate your recent support experience.\n\n**bold**\n\n_italic_\n\nunderscore\n\n- 11\n- 22\n- 33\n\nleft align\n\ncentre align\n\nright align\n\n[link](https://google.com)\n\ntiny\n\nsmall\n\ndefault\n\nlarge\n\nhuge\n\n--\n\nRegards,\n\n{{service\\_desk\\_name}}\n\n",
              survey_button_text: 'Take the survey',
              user_id: ticket.requester_id,
              user_email: ticket.requester.email
            }
          }
          allow(SidekiqWorker).to receive(:enqueue).with(ServiceBot::NotificationsWorker, expected_worker_payload).and_return(true)
          karafka.produce(survey_payload.to_json)
          consumer.consume
          expect(SidekiqWorker).to have_received(:enqueue).with(ServiceBot::NotificationsWorker, expected_worker_payload).once
        end

        it 'should not enqueue the ServiceBot notification for msteam survey with incorrect ticket id' do
          allow(account).to receive(:msteams_v2_account?).and_return(true)
          survey_payload = teams_trigger.tap do |hsh|
            hsh['data']['payload']['external_contact_id'] = @agent.id
            hsh['data']['payload']['transaction_id'] = Time.now.to_i
          end

          karafka.produce(survey_payload.to_json)
          expect_any_instance_of(Karafka::Csat::TeamsTriggerService).not_to receive(:notify_msteam_channel)
          consumer.consume
        end

        it 'should trigger the channel endpoint for msteam survey with correct payload' do
          allow(account).to receive(:msteams_v2_account?).and_return(true)
          survey_payload = teams_trigger.tap do |hsh|
            hsh['data']['payload']['external_contact_id'] = @agent.id
            hsh['data']['payload']['transaction_id'] = "#{SecureRandom.uuid}__#{ticket.display_id}"
          end

          expected_payload = {
            is_markdown: true,
            body: {
              'MS_TEAMS' => {
                'type' => 'ADAPTIVE_CARD',
                'card_info' => {
                  '$schema' => 'http://adaptivecards.io/schemas/adaptive-card.json',
                  'type' => 'AdaptiveCard',
                  'version' => '1.4',
                  'msteams' => { 'width' => 'Full' },
                  'body' => [
                    {
                      'type' => 'TextBlock',
                      'size' => 'Medium',
                      'weight' => 'Bolder',
                      'wrap' => true,
                      'text' => "Hi name,\n\nYour feedback matters! Please take a moment to rate your recent support experience.\n\n**bold**\n\n_italic_\n\nunderscore\n\n- 11\n- 22\n- 33\n\nleft align\n\ncentre align\n\nright align\n\n[link](https://google.com)\n\ntiny\n\nsmall\n\ndefault\n\nlarge\n\nhuge\n\n--\n\nRegards,\n\n{{service\\_desk\\_name}}\n\n"
                    },
                    {
                      'type' => 'ActionSet',
                      'actions' => [
                        {
                          'type' => 'Action.Submit',
                          'title' => 'Take the survey',
                          'id' => 'take_survey',
                          'data' => {
                            'msteams' => { 'type' => 'task/fetch' },
                            'survey_link' => "https://#{account.host}/survey/fill_survey/c/y6qB5D",
                            'action_id' => 'FS_SERVICE_BOT_MSTEAMS_SURVEY_IN_IFRAME'
                          }
                        }
                      ]
                    },
                    {
                      'type' => 'TextBlock',
                      'text' => "If the button doesn't work, try reinstalling the app or [use this link](https://#{account.host}/survey/fill_survey/c/y6qB5D).",
                      'wrap' => true,
                      'spacing' => 'Medium',
                      'isSubtle' => true,
                      'italic' => true
                    }
                  ]
                }
              }
            },
            realm: 'ms_teams',
            user_email: @agent.email,
            act_as: 'bot'
          }

          obj = ServiceBot::Actions::PostMessage.new(payload: '')
          allow(ServiceBot::Actions::PostMessage).to receive(:new).with({payload: expected_payload}).and_return(obj)
          allow(obj).to receive(:call).and_return(true)
          Sidekiq::Testing.inline! do
            karafka.produce(survey_payload.to_json)
            consumer.consume
            expect(obj).to have_received(:call).once
          end
        end

        it 'should not enqueue NotificationsWorker for msteam survey with incorrect agent id' do
          allow(account).to receive(:msteams_v2_account?).and_return(true)
          survey_payload = teams_trigger.tap do |hsh|
            hsh['data']['payload']['external_contact_id'] = Time.now.to_i
            hsh['data']['payload']['transaction_id'] = "#{SecureRandom.uuid}__#{ticket.display_id}"
          end

          karafka.produce(survey_payload.to_json)
          expect_any_instance_of(Karafka::Csat::TeamsTriggerService).not_to receive(:notify_msteam_channel)
          consumer.consume
        end

        it 'should not enqueue NotificationsWorker for msteam survey for non msteams_v2_account' do
          allow(account).to receive(:msteams_v2_account?).and_return(false)
          survey_payload = teams_trigger.tap do |hsh|
            hsh['data']['payload']['external_contact_id'] = @agent.id
            hsh['data']['payload']['transaction_id'] = "#{SecureRandom.uuid}__#{ticket.display_id}"
          end

          karafka.produce(survey_payload.to_json)
          expect_any_instance_of(Karafka::Csat::TeamsTriggerService).not_to receive(:notify_msteam_channel)
          consumer.consume
        end

        it 'should trigger the channel endpoint for slack user survey with correct payload' do
          allow(account).to receive(:slack_app).and_return(true)
          survey_payload = slack_trigger.tap do |hsh|
            hsh['data']['payload']['external_contact_id'] = @agent.id
            hsh['data']['payload']['transaction_id'] = "#{SecureRandom.uuid}__#{ticket.display_id}"
          end
          expected_payload = {
            is_markdown: false,
            body: {
              'SLACK' => {
                'blocks' => [
                  {
                    'type' => 'section',
                    'text' => {
                      'type' => 'mrkdwn',
                      'text' => "Your feedback matters! Please take a moment to rate your recent support experience.\n\n*bold*\n\n_italic_\n\nunderscore\n\n<https://google.com|link>\n\nRegards,\n\nfreshservice\n\n"
                    }
                  },
                  {
                    'type' => 'actions',
                    'elements' => [
                      {
                        'type' => 'button',
                        'text' => {
                          'type' => 'plain_text',
                          'text' => 'Take the survey in slack',
                          'emoji' => true
                        },
                        'url' => "https://#{account.host}/survey/fill_survey/c/YlhT44"
                      }
                    ]
                  }
                ]
              }
            },
            realm: 'slack',
            user_email: @agent.email,
            realm_thread_id: nil,
            realm_workspace_id: nil,
            reference_id: nil
          }

          obj = ServiceBot::Actions::PostMessage.new(payload: '')
          allow(ServiceBot::Actions::PostMessage).to receive(:new).with({payload: expected_payload}).and_return(obj)
          allow(obj).to receive(:call).and_return(true)
          Sidekiq::Testing.inline! do
            karafka.produce(survey_payload.to_json)
            consumer.consume
            expect(obj).to have_received(:call).once
          end
        end

        it 'should enqueues the ServiceBot notification worker for slack survey with correct parameters' do
          allow(account).to receive(:slack_app).and_return(true)
          survey_payload = slack_trigger.tap do |hsh|
            hsh['data']['payload']['external_contact_id'] = @agent.id
            hsh['data']['payload']['transaction_id'] = nil
          end

          expected_worker_payload = {
            config_name: :ticket_survey,
            object_id: @agent.id,
            channel_type: :service_bot_slack,
            options: {
              survey_id: '8505da88-a4fd-47c4-8033-f4219ecf47fe',
              survey_link: "https://#{account.host}/survey/fill_survey/c/YlhT44",
              survey_message: "Your feedback matters! Please take a moment to rate your recent support experience.\n\n*bold*\n\n_italic_\n\nunderscore\n\n<https://google.com|link>\n\nRegards,\n\nfreshservice\n\n",
              survey_button_text: 'Take the survey in slack',
              user_id: @agent.id,
              user_email: @agent.email,
              workspace_id: nil,
              doer_id: nil,
              model_changes: nil
            }
          }
          allow(SidekiqWorker).to receive(:enqueue).with(ServiceBot::ServiceBotNotificationsWorker, expected_worker_payload).and_return(true)
          karafka.produce(survey_payload.to_json)
          consumer.consume
          expect(SidekiqWorker).to have_received(:enqueue).with(ServiceBot::ServiceBotNotificationsWorker, expected_worker_payload).once
        end

        it 'should not enqueue the ServiceBot ServiceBotNotificationsWorker for slack survey with incorrect agent id' do
          allow(account).to receive(:slack_app).and_return(true)
          survey_payload = slack_trigger.tap do |hsh|
            hsh['data']['payload']['external_contact_id'] = Time.now.to_i
            hsh['data']['payload']['transaction_id'] = "#{SecureRandom.uuid}__#{ticket.display_id}"
          end

          karafka.produce(survey_payload.to_json)
          expect_any_instance_of(Karafka::Csat::SlackTriggerService).not_to receive(:notify_slack_channel)
          consumer.consume
        end

        it 'should not enqueue the ServiceBot ServiceBotNotificationsWorker for slack survey if slack app is not installed' do
          allow(account).to receive(:slack_app).and_return(false)
          survey_payload = slack_trigger.tap do |hsh|
            hsh['data']['payload']['external_contact_id'] = Time.now.to_i
            hsh['data']['payload']['transaction_id'] = "#{SecureRandom.uuid}__#{ticket.display_id}"
          end
          karafka.produce(survey_payload.to_json)
          expect_any_instance_of(Karafka::Csat::SlackTriggerService).not_to receive(:notify_slack_channel)
          consumer.consume
        end

        it 'should not enqueue the ServiceBot ServiceBotNotificationsWorker for slack survey with incorrect ticket id' do
          allow(account).to receive(:slack_app).and_return(true)
          survey_payload = slack_trigger.tap do |hsh|
            hsh['data']['payload']['external_contact_id'] = @agent.id
            hsh['data']['payload']['transaction_id'] = Time.now.to_i
          end

          expected_worker_payload = {
            config_name: :ticket_survey,
            object_id: @agent.id,
            channel_type: :service_bot_slack,
            options: {
              survey_id: '8505da88-a4fd-47c4-8033-f4219ecf47fe',
              survey_link: "https://#{account.host}/survey/fill_survey/c/YlhT44",
              survey_message: "Your feedback matters! Please take a moment to rate your recent support experience.\n\n*bold*\n\n_italic_\n\nunderscore\n\n<https://google.com|link>\n\nRegards,\n\nfreshservice\n\n",
              survey_button_text: 'Take the survey in slack',
              user_id: @agent.id,
              user_email: @agent.email,
              doer_id: nil,
              model_changes: nil
            }
          }
          karafka.produce(survey_payload.to_json)
          expect(SidekiqWorker).not_to(receive(:enqueue).with(ServiceBot::ServiceBotNotificationsWorker, expected_worker_payload))
          consumer.consume
        end

        it 'should enqueues the ServiceBot ServiceBotNotificationsWorker for slack survey with correct parameters' do
          allow(account).to receive(:slack_app).and_return(true)
          survey_payload = slack_trigger.tap do |hsh|
            hsh['data']['payload']['external_contact_id'] = @agent.id
            hsh['data']['payload']['transaction_id'] = nil
          end

          expected_worker_payload = {
            config_name: :ticket_survey,
            object_id: @agent.id,
            channel_type: :service_bot_slack,
            options: {
              survey_id: '8505da88-a4fd-47c4-8033-f4219ecf47fe',
              survey_link: "https://#{account.host}/survey/fill_survey/c/YlhT44",
              survey_message: "Your feedback matters! Please take a moment to rate your recent support experience.\n\n*bold*\n\n_italic_\n\nunderscore\n\n<https://google.com|link>\n\nRegards,\n\nfreshservice\n\n",
              survey_button_text: 'Take the survey in slack',
              user_id: @agent.id,
              user_email: @agent.email,
              workspace_id: nil,
              doer_id: nil,
              model_changes: nil
            }
          }
          allow(SidekiqWorker).to receive(:enqueue).with(ServiceBot::ServiceBotNotificationsWorker, expected_worker_payload).and_return(true)
          karafka.produce(survey_payload.to_json)
          consumer.consume
          expect(SidekiqWorker).to have_received(:enqueue).with(ServiceBot::ServiceBotNotificationsWorker, expected_worker_payload).once
        end
      end
    end
  end
end
