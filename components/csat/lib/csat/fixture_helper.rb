# frozen_string_literal: true
module Csat
  module FixtureHelper
    def construct_branding_details
      return {} if portal_preferences.blank?
      {
        button_focus: portal_preferences['textColor'],
        button_text: portal_preferences['nav_background'],
        survey_background: portal_preferences['bg_color'],
        question_background: portal_preferences['nav_background'],
        question_text: portal_preferences['textColor'],
        message: portal_preferences['secondaryColor'],
        title: portal_preferences['textColor']
      }
    end

    def portal_preferences
      @portal_preferences ||= begin
        return portal.template.preferences unless portal.portal_designer? && portal.version_id
        portal.current_version.preferences
      end
    end

    def portal
      @portal ||= Account.current.main_portal_from_cache
    end

    # fixture method
    def set_survey_info(survey_trigger, survey)
      survey_trigger.created_by = User.current.id
      survey_trigger.updated_by = User.current.id
      survey_trigger.workspace_id = Workspace.current.display_id
      survey_trigger.module_id = Constants::MODULE_TYPES[:ticket]
      survey_trigger.survey_id = survey['id']
      survey_trigger.survey_info = { 'name': survey['name'], 'state': 'ACTIVE', 'workspace_id': survey['workspace_id'], 'api_name': survey['api_name'] }
    end

    def helpdesk_rebranding_theme
      {
        'palette': construct_branding_details,
        'typography': {
          'font_family': 'default',
          'title': 'huge',
          'message': 'medium',
          'question': 'medium',
          'choices_answers': 'medium',
          'rating_labels': 'small'
        },
        'advanced': {}
      }
    end

    def thank_you_question
      {
        'text' => Constants::DEFAULT_THANK_YOU_MESSAGE,
        'name' => 'TY_0',
        'required' => false,
        'deleted' => false,
        'type_info' => {
          'question_type' => 'THANK_YOU',
          'header_text' => 'Thank you!'
        }
      }
    end

    def meta_details
      {
        'branch_separate_page': true,
        'action_button': {
          'submit': 'Submit',
          'next': 'Next',
          'skip': 'Skip',
          'clear_selection': 'Clear selection'
        },
        'scoring_configuration': {
          'is_advanced_scoring_enabled': true,
          'score_range': [
            { 'id': '1', 'min': 0, 'max': 40, 'label': 'Negative' },
            { 'id': '2', 'min': 41, 'max': 60, 'label': 'Neutral' },
            { 'id': '3', 'min': 61, 'max': 100, 'label': 'Positive' }
          ]
        },
        'header_alignment': 'center',
        'progress_bar': true,
        'survey_layout': 'card',
        'show_survey_logo': true,
        'is_modified': true,
        'created_by': User.current.id.to_s,
        'updated_by': User.current.id.to_s
      }
    end

    def upload_survey_thank_you_image(survey)
      begin
        thank_you_question = survey.dig('question_details', 'questions')&.detect { |q| q['name'] == 'TY_0' }
        return unless thank_you_question
        thank_you_question_id = thank_you_question['id']
        image_file = AssetHelper.cdn_url('csat/survey-serv-thankyou-logo.png')
        filename = File.basename(image_file.split('?').first)
        image_content = get_image_content(image_file)
        file = Faraday::UploadIO.new(StringIO.new(image_content), MIME::Types.type_for(filename).first.content_type, filename)
        result = ::Csat::SurveyService.call(action: :survey_question_upload_image, params: { survey_id: survey['id'], question_id: thank_you_question_id, image_file: file })
        Rails.logger.info "Failed to upload survey thanks image:: #{survey['id']}" and return unless result.key?(:image_url)
        thank_you_question['type_info']['meta'] = result
        ::Csat::SurveyService.call(action: :survey_question_update, params: { survey_id: survey['id'], question_id: thank_you_question_id, question: thank_you_question })
      rescue => e
        Rails.logger.error "Error uploading thank you image in survey: #{survey['id']} #{e.message}"
      end
    end
  end
end
