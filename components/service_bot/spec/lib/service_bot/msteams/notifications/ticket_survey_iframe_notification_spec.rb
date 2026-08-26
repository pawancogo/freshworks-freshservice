# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::Msteams::Notifications::TicketSurveyIframeNotification do
  let(:params) do
    {
      survey_id: '8505da88-a4fd-47c4-8033-f4219ecf47fe',
      survey_link: 'https://localhost.freshgenie.com/survey/fill_survey/c/y6qB5D',
      survey_portal_link: 'https://localhost.freshgenie.com/survey/fill_survey/c/y6qB5D',
      survey_message: "Hi name,\n\nYour feedback matters! Please take a moment to rate your recent support experience.\n\n**bold**\n\n_italic_\n\nunderscore\n\n- 11\n- 22\n- 33\n\nleft align\n\ncentre align\n\nright align\n\n[link](https://google.com)\n\ntiny\n\nsmall\n\ndefault\n\nlarge\n\nhuge\n\n--\n\nRegards,\n\n{{service\\_desk\\_name}}\n\n",
      survey_button_text: 'Take the survey',
      user_id: 1,
      user_email: Faker::Internet.email
    }
  end

  let(:notification) { described_class.new(params) }

  context 'iframe notification' do
    let(:expected_payload) do
      {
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
                        'survey_link' => 'https://localhost.freshgenie.com/survey/fill_survey/c/y6qB5D',
                        'action_id' => 'FS_SERVICE_BOT_MSTEAMS_SURVEY_IN_IFRAME'
                      }
                    }
                  ]
                },
                {
                  'type' => 'TextBlock',
                  'text' => "If the button doesn't work, try reinstalling the app or [use this link](https://localhost.freshgenie.com/survey/fill_survey/c/y6qB5D).",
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
        user_email: params[:user_email],
        act_as: 'bot'
      }
    end

    it 'sends sent iframe notification with proper payload' do
      allow_any_instance_of(ServiceBot::Msteams::Notifications::TicketSurveyIframeNotification).to receive(:payload).and_return(expected_payload)

      obj = ServiceBot::Actions::PostMessage.new(payload: '')
      allow(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: expected_payload).and_return(obj)

      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: expected_payload).once
      notification.call
    end
  end
end
