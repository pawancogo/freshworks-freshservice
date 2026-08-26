# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::ExperienceHandler::Msteams::TicketSurvey do
  let(:params) do
    {
      'event' => 'INTERACTION',
      'app_users' => [
        {
          'profile' => {
            'profile_unique_id' => '17359152244nuwftrsth99mjzhiakmunh6d@example.com',
            'external_user_id' => 463
          },
          'user_id' => 463
        }
      ],
      'client' => {
        'account_id' => 1,
        'channel_id' => 7839866231326600314,
        'organisation_id' => '460372376810632643'
      },
      'channel_type' => 'MS_TEAMS',
      'action_block' => {
        'payload_type' => 'task/fetch',
        'scope' => 'personal',
        'action_id' => 'invoke',
        'payload' => {
          'name' => 'task/fetch',
          'type' => 'invoke',
          'replyToId' => '1663307160671',
          'value' => {
            'data' => {
              'action_id' => 'FS_SERVICE_BOT_MSTEAMS_SURVEY_IN_IFRAME',
              'type' => 'task/fetch',
              'survey_link' => 'https://www.freshworks.com/survey/123'
            },
            'context' => {}
          }
        }
      },
      'received_at' => 1663307371487,
      'version' => 'channel',
      'id' => 'msteams',
      'format' => 'json',
      'controller' => 'service_bot/channel/experience',
      'action' => 'create',
      'experience' => {
        'event' => 'INTERACTION',
        'app_users' => [
          {
            'profile' => {
              'profile_unique_id' => '17359152244nuwftrsth99mjzhiakmunh6d@example.com',
              'external_user_id' => 463
            },
            'user_id' => 463
          }
        ],
        'client' => {
          'account_id' => 1,
          'channel_id' => 7839866231326600314,
          'organisation_id' => '460372376810632643'
        },
        'channel_type' => 'MS_TEAMS',
        'action_block' => {
          'payload_type' => 'task/fetch',
          'scope' => 'personal',
          'action_id' => 'invoke',
          'payload' => {
            'name' => 'task/fetch',
            'type' => 'invoke',
            'replyToId' => '1663307160671',
            'value' => {
              'data' => {
                'action_id' => 'FS_SERVICE_BOT_MSTEAMS_SURVEY_IN_IFRAME',
                'type' => 'task/fetch',
                'survey_link' => 'https://www.freshworks.com/survey/123'
              },
              'context' => {}
            }
          }
        },
        'received_at' => 1663307371487
      },
      'k' => 'fs_staging'
    }.with_indifferent_access
  end

  let(:ticket_survey) { described_class.new(params: params) }

  let(:response_payload) do
    {
      type: 'task',
      view: {
        task: {
          value: {
            title: '',
            height: 'large',
            width: 'medium',
            url: 'https://www.freshworks.com/survey/123'
          },
          type: 'continue'
        },
        responseType: 'task'
      }
    }
  end

  context 'ticket survey' do
    it 'generates the correct iframe payload' do
      expect(ticket_survey.call).to eq(response_payload)
    end
  end
end
