# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::Slack::Notifications::Dm::TicketSurvey do
  before { @agent.make_current }
  before_all do
    @agent.make_current
  end

  let(:params) do
    {
      object_id: 1,
      options: {
        survey_id: '8505da88-a4fd-47c4-8033-f4219ecf47fe',
        survey_link: 'https://localhost.freshgenie.com/survey/fill_survey/c/YlhT44',
        survey_message: "Your feedback matters! Please take a moment to rate your recent support experience.\n\n*bold*\n\n_italic_\n\nunderscore\n\n<https://google.com|link>\n\nRegards,\n\nfreshservice\n\n",
        survey_button_text: 'Take the survey in slack',
        user_id: 1,
        user_email: @agent.email,
        doer_id: 1,
        model_changes: nil
      }
    }
  end

  let(:ticket_survey) { described_class.new(params: params) }

  context 'ticket survey' do
    let(:expected_payload) do
      {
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
                    'url' => 'https://localhost.freshgenie.com/survey/fill_survey/c/YlhT44'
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
    end

    it 'sends the correct survey notification payload' do
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: expected_payload).and_return(double(call: true))

      expect(ticket_survey.call).to be_truthy
    end
  end
end
