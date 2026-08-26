# frozen_string_literal: true
require 'spec_helper'

def announcement_double(overrides = {})
  default = {
    slack_configs: { channel_ids: ['12345'], send_as: nil },
    title: 'Sample Announcement',
    first_post: double('post', body_html: '<div>Sample Announcement</div>'),
    user: double('User', name: 'Sample User'),
    planned_start_date: Time.zone.now
  }
  double('Announcement', default.merge(overrides))
end

describe 'send_announcement.json.erb' do
  context 'when act_as is bot' do
    it "renders Posted by user's name" do
      expected_output = {
        text: 'Sample Announcement',
        blocks: [
          {
            type: 'header',
            text: {
              type: 'plain_text',
              text: 'Sample Announcement',
              emoji: true
            }
          },
          {
            type: 'section',
            text: {
              type: 'mrkdwn',
              text: 'Sample Announcement'
            }
          },
          {
            type: 'divider'
          },
          {
            type: 'context',
            elements: [
              {
                type: 'mrkdwn',
                text: '*Posted by:* Sample User'
              }
            ]
          }
        ]
      }
      template_params = {
        announcement: announcement_double,
        act_as: :bot
      }
      expect(SlackBlockKitBuilder.render(params: template_params, template: :send_announcement).deep_symbolize_keys).to eq(expected_output)
    end
  end
  context 'when act_as is not nil' do
    it 'renders template with sent via Servicebot' do
      template_params = {
        announcement: announcement_double,
        act_as: :user
      }
      expected_output = {
        text: 'Sample Announcement',
        blocks: [
          {
            type: 'header',
            text: {
              type: 'plain_text',
              text: 'Sample Announcement',
              emoji: true
            }
          },
          {
            type: 'section',
            text: {
              type: 'mrkdwn',
              text: 'Sample Announcement'
            }
          },
          {
            type: 'divider'
          },
          {
            type: 'context',
            elements: [
              {
                type: 'mrkdwn',
                text: '*Sent using Servicebot*'
              }
            ]
          }
        ]
      }
      expect(SlackBlockKitBuilder.render(params: template_params, template: :send_announcement).deep_symbolize_keys).to eq(expected_output)
    end
  end
  context 'when description is long' do
    it 'splits the description sentences of length less than limited characters' do
      long_description = "Dinosaurs are a diverse group of reptiles[note 1] of the clade Dinosauria\n. They first appeared during the Triassic period, between 245 and 233.23 million years ago (mya), although the exact origin and timing of the evolution of dinosaurs is a subject of active research. They became the dominant terrestrial vertebrates after the Triassic–Jurassic extinction event 201.3 mya and their dominance continued throughout the Jurassic and Cretaceous periods."
      template_params = {
        announcement: announcement_double(first_post: double('post', body_html: long_description)),
        act_as: :user
      }
      stub_const('ServiceBot::SNIPPET_LENGTH', 100)
      expected_output = {
        text: 'Sample Announcement',
        blocks: [
          {
            type: 'header',
            text: {
              type: 'plain_text',
              text: 'Sample Announcement',
              emoji: true
            }
          },
          {
            type: 'section',
            text: {
              type: 'mrkdwn',
              text: 'Dinosaurs are a diverse group of reptiles[note 1] of the clade Dinosauria . They first appeared ...'
            }
          },
          {
            type: 'section',
            text: {
              type: 'mrkdwn',
              text: '... during the Triassic period, between 245 and 233.23 million years ago (mya), although the exact ...'
            }
          },
          {
            type: 'section',
            text: {
              type: 'mrkdwn',
              text: '... origin and timing of the evolution of dinosaurs is a subject of active research. They became the ...'
            }
          },
          {
            type: 'section',
            text: {
              type: 'mrkdwn',
              text: '... dominant terrestrial vertebrates after the Triassic–Jurassic extinction event 201.3 mya and their ...'
            }
          },
          {
            type: 'section',
            text: {
              type: 'mrkdwn',
              text: '... dominance continued throughout the Jurassic and Cretaceous periods.'
            }
          },
          {
            type: 'divider'
          },
          {
            type: 'context',
            elements: [
              {
                type: 'mrkdwn',
                text: '*Sent using Servicebot*'
              }
            ]
          }
        ]
      }
      expect(SlackBlockKitBuilder.render(params: template_params, template: :send_announcement).deep_symbolize_keys).to eq(expected_output)
    end
  end
end
