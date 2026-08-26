# frozen_string_literal: true
module Csat
  module ScheduledFixtureHelper
    def nps_survey
      {
        'name' => "#{Constants::DEFAULT_SCHEDULED_SURVEY_NAME} (#{Workspace.current.name})",
        'type' => 'NONE',
        'state' => 'ACTIVE',
        'is_active' => true,
        'is_template' => false,
        'question_details' => question_details,
        'ui_branding' => { 'name' => portal.name },
        'meta' => meta_details,
        'template' => false,
        'workspace_id' => Workspace.current.display_id.to_s,
        'blocks' => blocks,
        'theme' => helpdesk_rebranding_theme,
        'theme_type' => ['NPS'],
        'created_by' => User.current.id.to_s,
        'updated_by' => User.current.id.to_s
      }
    end

    def question_details
      {
        'questions' => [
          thank_you_question,
          nps_question,
          long_text_question
        ]
      }
    end

    def nps_question
      {
        'text' => Constants::DEFAULT_SCHEDULED_NPS_QUESTION_NAME,
        'name' => 'Q_32izk',
        'required' => false,
        'deleted' => false,
        'type_info' => {
          'question_type' => 'RANGE',
          'question_theme' => 'NPS',
          'type_variant' => 'NUMBER',
          'scale_properties' => {
            'order' => 'ascending',
            'range' => [
              { 'id' => '1', 'min' => 0, 'max' => 6, 'label' => 'detractor' },
              { 'id' => '2', 'min' => 7, 'max' => 8, 'label' => 'passive' },
              { 'id' => '3', 'min' => 9, 'max' => 10, 'label' => 'promoter' }
            ],
            'labels' => {
              'preference' => 'edges',
              'values' => %w(Unlikely Likely)
            }
          },
          'meta' => {
            'use_rating_for_analytics' => true
          }
        },
        'dependent_blocks' => [
          { 'condition_type' => 'ALL', 'next_block' => 'B2' }
        ]
      }
    end

    def long_text_question
      {
        'text' => Constants::DEFAULT_SCHEUDLED_LONG_TEXT_QUESTION_NAME,
        'name' => 'Q_i_jci',
        'required' => false,
        'deleted' => false,
        'type_info' => {
          'question_type' => 'PARAGRAPH',
          'comment' => true
        },
        'dependent_blocks' => [
          { 'condition_type' => 'ALL', 'next_block' => 'TY' }
        ]
      }
    end

    def blocks
      [
        {
          'name' => 'B1',
          'title' => 'Q1',
          'order' => 1,
          'required' => true,
          'is_deleted' => false,
          'question_name' => 'Q_32izk',
          'nav_option' => 'NEXT'
        },
        {
          'name' => 'B2',
          'title' => 'Q2',
          'order' => 2,
          'required' => false,
          'is_deleted' => false,
          'question_name' => 'Q_i_jci',
          'nav_option' => 'NEXT'
        },
        {
          'name' => 'TY',
          'title' => 'Thank you',
          'order' => 3,
          'required' => false,
          'is_deleted' => false,
          'question_name' => 'TY_0',
          'nav_option' => 'END'
        }
      ]
    end
  end
end
