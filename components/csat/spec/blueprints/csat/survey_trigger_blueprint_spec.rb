# frozen_string_literal: true

require 'rails_helper'
module Csat
  RSpec.describe SurveyTriggerBlueprint, type: :blueprint do

    before do
      @account.make_current
      @agent.make_current
    end

    let(:survey_trigger) { FactoryBot.create(:csat_survey_trigger, event: { 'name' => 'priority', 'from' => '1', 'to' => '3' }) }
    let(:blueprint) { SurveyTriggerBlueprint }

    describe 'associated_skeleton view' do
      subject { blueprint.render_as_json(survey_trigger, view: :associated_skeleton) }

      it 'includes the correct fields' do
        expect(subject).to include(
          'name' => survey_trigger.name,
          'description' => survey_trigger.description,
          'survey_id' => survey_trigger.survey_id,
          'survey' => survey_trigger.survey_info,
          'position' => survey_trigger.position
        )
      end

      it 'does not include fields not specified in the view' do
        expect(subject).not_to have_key('event')
        expect(subject).not_to have_key('audience')
        expect(subject).not_to have_key('active')
        expect(subject).not_to have_key('channels')
        expect(subject).not_to have_key('condition_data')
        expect(subject).not_to have_key('regulate')
        expect(subject).not_to have_key('survey_link_expiry_in_days')
        expect(subject).not_to have_key('reminder_days')
      end
    end

    describe 'skeleton view, private_show view' do
      subject { blueprint.render_as_json(survey_trigger, view: :skeleton) }

      it 'includes all the fields' do
        expect(subject).to include(
          'name' => survey_trigger.name,
          'description' => survey_trigger.description,
          'survey_id' => survey_trigger.survey_id,
          'survey' => survey_trigger.survey_info,
          'event' => survey_trigger.event,
          'audience' => survey_trigger.audience,
          'active' => survey_trigger.active?,
          'channels' => survey_trigger.channels.reject { |channel| channel['hidden'] == true },
          'trigger_type' => survey_trigger.trigger_type_before_type_cast,
          'condition_data' => survey_trigger.condition_data,
          'regulate' => survey_trigger.regulate,
          'survey_link_expiry_in_days' => survey_trigger.survey_link_expiry_in_days,
          'reminder_days' => survey_trigger.reminder_days,
          'created_by_name' => survey_trigger.user.deactivated_name,
          'schedule' => survey_trigger.schedule
        )
      end
    end
  end
end
