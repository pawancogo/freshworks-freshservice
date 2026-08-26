# frozen_string_literal: true
module Csat
  module TransactionalFixtureHelper
    def employee_satisfaction_survey
      {
        'name': WorkspaceStrategies::Helpers::SurveyHelper.fetch('default_survey_name'),
        'type': 'NONE',
        'state': 'ACTIVE',
        'is_active': true,
        'is_template': false,
        'question_details': question_details,
        'ui_branding': { 'name': portal.name },
        'meta': meta_details,
        'template': false,
        'header_message': WorkspaceStrategies::Helpers::SurveyHelper.fetch('survey_info_message'),
        'workspace_id': Workspace.current.display_id.to_s,
        'blocks': blocks,
        'theme': helpdesk_rebranding_theme,
        'theme_type': ['NONE'],
        'created_by' => User.current.id.to_s,
        'updated_by' => User.current.id.to_s
      }
    end

    def question_details
      {
        'questions': [
          thank_you_question,
          rating_question,
          long_text_question
        ]
      }
    end

    def blocks
      [
        { 'name': 'B1', 'title': 'Q1', 'order': 1, 'required': true, 'is_deleted': false, 'question_name': 'Q_qxi9a', 'nav_option': 'NEXT' },
        { 'name': 'B2', 'title': 'Q2', 'order': 2, 'required': false, 'is_deleted': false, 'question_name': 'Q_57pp9', 'nav_option': 'NEXT' },
        { 'name': 'TY', 'title': 'Thank you', 'order': 3, 'required': false, 'is_deleted': false, 'question_name': 'TY_0', 'nav_option': 'END' }
      ]
    end

    def rating_question
      {
        'text' => Constants::DEFAULT_RATING_QUESTION_NAME,
        'name' => 'Q_qxi9a',
        'question_weightage' => question_weightage,
        'required' => false,
        'deleted' => false,
        'type_info' => rating_question_type_info,
        'dependent_blocks' => [
          { 'condition_type' => 'ALL', 'next_block' => 'B2' }
        ],
        'meta' => { 'use_rating_for_analytics' => false }
      }
    end

    def question_weightage
      {
        'weightage' => {
          '1' => 0,
          '2' => 1,
          '3' => 2,
          '4' => 3,
          '5' => 4
        },
        'scoring_enabled' => true
      }
    end

    def rating_question_type_info
      {
        'comment' => false,
        'driver' => false,
        'question_comment' => false,
        'question_comment_required' => false,
        'question_type' => 'RANGE',
        'type_variant' => 'EMOJI',
        'scale_properties' => scale_properties
      }
    end

    def scale_properties
      {
        'order' => 'ascending',
        'range' => [
          { 'id' => '1', 'min' => 1, 'max' => 2, 'label' => 'negative' },
          { 'id' => '2', 'min' => 3, 'max' => 4, 'label' => 'neutral' },
          { 'id' => '3', 'min' => 5, 'max' => 5, 'label' => 'positive' }
        ],
        'button_style' => { 'shape' => 'curved', 'type' => 'standard' },
        'labels' => {
          'preference' => 'all',
          'values' => [
            'Very dissatisfied',
            'Dissatisfied',
            'Neutral',
            'Satisfied',
            'Very satisfied'
          ]
        }
      }
    end

    def long_text_question
      {
        'text': Constants::DEFAULT_LONG_TEXT_QUESTION_NAME,
        'name': 'Q_57pp9',
        'required': false,
        'deleted': false,
        'type_info': {
          'comment': true,
          'driver': false,
          'question_comment': false,
          'question_comment_required': false,
          'question_type': 'PARAGRAPH',
          'type_variant': 'TEXT'
        },
        'dependent_blocks': [{ 'condition_type': 'ALL', 'next_block': 'TY' }],
        'meta': { 'use_rating_for_analytics': false }
      }
    end
  end
end
