# frozen_string_literal: true

require 'spec_helper'

describe AuditLog::Transformers::Csat::Survey do
  include ApiV2Helper

  let(:klass) { AuditLog::Transformers::Csat::Survey }

  context 'Survey Audit' do

    before(:each) do
      allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
      allow_any_instance_of(Account).to(receive(:itsm_csat_audit_logs?).and_return(true))
      allow_any_instance_of(AuditLog::Transformers::Csat::SurveyTranslationHelper).to receive(:translate_field) { |_, key| key }
    end

    it 'create survey with system user' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/create.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:actor][:id] = @account.system_user_from_cache.id.to_s
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/create.json')
      expected_output = read_json_file(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it 'migration - create survey' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/migration_create.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      expect(class_obj.transform).to be_nil
    end

    it 'update survey with scoring & progress_bar with active user' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      user = add_test_agent(@account)
      hypertrail_response[:data][:actor][:id] = user.id.to_s
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/update.json')
      expected_output = read_json_file(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it 'update survey with progress_bar enabled' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/update_with_progress_bar.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/update_with_progress_bar.json')
      expected_output = read_json_file(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it 'update survey with translation' do
      translated_field_hash = { 'progress_bar' => 'Fortschrittsanzeige', 'scoring' => 'Punktevergabe' }
      allow_any_instance_of(AuditLog::Transformers::Csat::SurveyTranslationHelper).to receive(:translate_field) do |_, key, _|
        translated_field_hash[key]
      end
      input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/update.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/update_with_translation.json')
      expected_output = read_json_file(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it 'create survey with description' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/create.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:survey][:desc] = nil
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/create.json')
      expected_output = read_json_file(output_file_path)
      expected_output.delete_at(1)
      expect(transformed).to eq(expected_output)
    end

    it 'create survey with display logic' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/create_with_display_logic.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/create_with_display_logic.json')
      expected_output = read_json_file(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it 'delete survey' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/delete.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t('audit_log.survey.destroy.name')]
      expect(transformed).to eq(expected_output)
    end

    it 'pass invalid payload type in survey transformer' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/delete.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:payload_type] = 'invalid_payload'
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform
      expect(transformed).to eq(nil)
    end

    it 'return nil if csat_survey_serv flag is disabled' do
      allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(false))
      input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/create.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform
      expect(transformed).to eq(nil)
    end

    it 'return nil if itsm_csat_audit_logs flag is disabled' do
      allow_any_instance_of(Account).to(receive(:itsm_csat_audit_logs?).and_return(false))
      input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/create.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform
      expect(transformed).to eq(nil)
    end

    it 'activate survey state' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/survey_state.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t('audit_log.survey.update.activate')]
      expect(transformed).to eq(expected_output)
    end

    it 'paused survey state' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/survey_state.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:prev_survey_data] = nil
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_output = []
      expected_output << [I18n.t('audit_log.survey.update.pause')]
      expect(transformed).to eq(expected_output)
    end

    it 'return empty output when prev and new survey state is same' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/survey_state.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:prev_survey_data][:state] = 1
      hypertrail_response[:data][:survey][:state] = 1
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform
      expect(transformed).to eq(nil)
    end

    it 'update design setting and action button for survey' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/survey_design_and_action_button_update.json')
      hypertrail_response = read_json_file(input_file_path)
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/survey_design_and_action_button_update.json')
      expected_output = read_json_file(output_file_path)
      expect(transformed).to eq(expected_output)
    end

    it 'update design setting and action button for survey and set value to empty' do
      input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/survey_design_and_action_button_update.json')
      hypertrail_response = read_json_file(input_file_path)
      hypertrail_response[:data][:content][:changes][:submit][0] = nil
      hypertrail_response[:data][:content][:changes][:clear_selection][1] = nil
      hypertrail_response[:data][:content][:changes][:show_logo] = %w[disabled enabled]
      class_obj = klass.new(hypertrail_response[:data], {})
      transformed = class_obj.transform[:changes]
      expected_size = 5
      expect(transformed.size).to eq(expected_size)
    end

    context 'survey question' do
      it 'create range questions' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/range_question_create.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/range_question_create.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'create range questions without choice' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/range_question_create_without_choice_val.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/range_question_create_without_choice_val.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'create range questions with translation' do
        translated_field_hash = { 'type_variant' => 'Bewertungstyp', 'order' => 'Bewertungsreihenfolge', 'type' => 'Schaltflächenstil', 'shape' => 'Schaltflächenform', 'point_scale' => 'Punkteskala', 'rating_labels' => 'Bewertungsbeschriftungen', 'weightage' => 'Punktevergabe', 'preference' => 'Bewertungsbeschriftungen anzeigen', 'scoring_enabled' => 'Punkte für Auswahl vergeben', 'scale_starts_from' => 'Skala beginnt bei', 'required' => 'Diese Frage ist verpflichtend', 'question_hint' => 'Hinweis zur Frage', 'title' => 'Fragekennung', 'text' => 'Fragetext', 'footer_text' => 'Hilfetext zur Frage' }
        allow_any_instance_of(AuditLog::Transformers::Csat::SurveyTranslationHelper).to receive(:translate_field) do |_, key, _|
          translated_field_hash[key]
        end
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/range_question_create.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/range_question_create_with_translation.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'create rating questions' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/rating_question_create.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/rating_question_create.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'create number and message question' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/number_and_message_question_create.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/number_message_question_create.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'create number question with allow decimal true' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/number_and_message_question_create.json')
        hypertrail_response = read_json_file(input_file_path)
        question_hash = hypertrail_response[:data][:survey][:question_details][:questions].detect { |ques| ques[:name] == 'Q_893kp' }
        question_hash[:type_info][:number_field][:decimal] = true
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = 3
        expect(transformed.size).to eq(expected_output)
      end

      it 'update number and message question' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/number_and_message_question_update.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/number_message_question_update.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'update message question with rating label as blank' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/number_and_message_question_update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes][:questions][:Q_w11x0][:rating_labels] = []
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = 4
        expect(transformed.size).to eq(expected_output)
      end

      it 'create range questions with assign score for choices as true' do
        question_name = 'Q_2xs98'
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/range_question_create.json')
        hypertrail_response = read_json_file(input_file_path)
        question_hash = hypertrail_response[:data][:survey][:question_details][:questions].detect { |ques| ques[:name] == question_name }
        question_hash[:meta][:use_rating_for_analytics] = true
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = 5
        expect(transformed.size).to eq(expected_output)
      end

      it 'update range questions' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/range_question_update.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/range_question_update.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'update range questions with translation' do
        translated_field_hash = { 'type_variant' => 'Bewertungstyp', 'order' => 'Bewertungsreihenfolge', 'type' => 'Schaltflächenstil', 'shape' => 'Schaltflächenform', 'point_scale' => 'Punkteskala', 'rating_labels' => 'Bewertungsbeschriftungen', 'weightage' => 'Scoring', 'preference' => 'Bewertungsbeschriftungen anzeigen', 'scoring_enabled' => 'Punkte für Auswahl vergeben', 'scale_starts_from' => 'Skala beginnt bei' }
        allow_any_instance_of(AuditLog::Transformers::Csat::SurveyTranslationHelper).to receive(:translate_field) do |_, key, _|
          translated_field_hash[key]
        end
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/range_question_update.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/range_question_update_with_translation.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'update survey with deleted question changes' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/update_with_deleted_questions.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/update_with_deleted_questions.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'update range questions with point scale and score' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/range_question_update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes][:questions][:Q_2xs98][:weightage] = Faker::Lorem.word
        hypertrail_response[:data][:content][:changes][:questions][:Q_2xs98][:point_scale] = [1, 2]
        hypertrail_response[:data][:content][:changes][:questions][:Q_2xs98][:use_rating_for_analytics] = [false, true]
        hypertrail_response[:data][:content][:changes][:questions][:Q_2xs98][:question_hint] = %w[false true]
        hypertrail_response[:data][:content][:changes][:desc] = %w[abc def]
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = 4
        expect(transformed.size).to eq(expected_output)
      end

      it 'create thank you and yes/no questions' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/yes_no_and_thank_you_question_create.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/yes_no_and_thank_you_question_create.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'create thank you and yes/no questions with translation' do
        translated_field_hash = { 'required' => 'Diese Frage ist verpflichtend', 'question_hint' => 'Fragehinweis', 'type_variant' => 'Bewertungstyp', 'scoring_enabled' => 'Punkte für Optionen vergeben', 'preference' => 'Beschriftung anzeigen', 'order' => 'Bewertungsreihenfolge umkehren', 'reverse_rating_order' => 'Bewertungsreihenfolge umkehren', 'rating_labels' => 'Bewertungsbeschriftungen', 'show_review_links' => 'Rezensionslinks anzeigen', 'show_social_links' => 'Soziale Links anzeigen', 'show_custom_button' => 'Benutzerdefinierte Schaltfläche anzeigen', 'redirectUrl' => 'Weiterleiten zu', 'redirectDelay' => 'Weiterleitung nach', 'redirect_url' => 'Weiterleiten zu', 'redirect_delay' => 'Weiterleitung nach', 'header_text' => 'Kopfzeilentext', 'image_url' => 'Dankeschön-Bild', 'scoring_enabled' => 'Scoring aktiviert' }
        allow_any_instance_of(AuditLog::Transformers::Csat::SurveyTranslationHelper).to receive(:translate_field) do |_, key, _|
          translated_field_hash[key]
        end
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/yes_no_and_thank_you_question_create.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/yes_no_and_thank_you_question_create_with_translation.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'update thank you and yes/no questions' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/yes_no_and_thank_you_question_update.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/yes_no_and_thank_you_question_update.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'update thank you and yes/no questions with translation' do
        translated_field_hash = { 'Scoring' => 'Bewertung', 'required' => 'Diese Frage ist verpflichtend', 'question_hint' => 'Fragehinweis', 'type_variant' => 'Bewertungstyp', 'scoring_enabled' => 'Punkte für Optionen vergeben', 'preference' => 'Beschriftung anzeigen', 'order' => 'Bewertungsreihenfolge umkehren', 'reverse_rating_order' => 'Bewertungsreihenfolge umkehren', 'rating_labels' => 'Bewertungsbeschriftungen', 'show_review_links' => 'Rezensionslinks anzeigen', 'show_social_links' => 'Soziale Links anzeigen', 'show_custom_button' => 'Benutzerdefinierte Schaltfläche anzeigen', 'redirectUrl' => 'Weiterleiten zu', 'redirectDelay' => 'Weiterleitung nach', 'redirect_url' => 'Weiterleiten zu', 'redirect_delay' => 'Weiterleitung nach', 'header_text' => 'Kopfzeilentext', 'image_url' => 'Dankeschön-Bild', 'scoring_enabled' => 'Scoring aktiviert' }
        allow_any_instance_of(AuditLog::Transformers::Csat::SurveyTranslationHelper).to receive(:translate_field) do |_, key, _|
          translated_field_hash[key]
        end
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/yes_no_and_thank_you_question_update.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/yes_no_and_thank_you_question_update_with_translation.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'create thank you question with show_review_links enabled false' do
        question_name = 'Q_yn0xa'
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/yes_no_and_thank_you_question_create.json')
        hypertrail_response = read_json_file(input_file_path)
        question_hash = hypertrail_response[:data][:survey][:question_details][:questions].detect { |ques| ques[:name] == question_name }
        question_hash[:type_info][:meta][:show_social_links][:is_enabled] = false
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = 3
        expect(transformed.size).to eq(expected_output)
      end

      it 'create thank you question with required as true' do
        question_name = 'Q_yn0xa'
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/yes_no_and_thank_you_question_create.json')
        hypertrail_response = read_json_file(input_file_path)
        question_hash = hypertrail_response[:data][:survey][:question_details][:questions].detect { |ques| ques[:name] == question_name }
        question_hash[:required] = true
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = 3
        expect(transformed.size).to eq(expected_output)
      end

      it 'update thank you question with show_custom_button present' do
        question_name = 'Q_yn0xa'
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/yes_no_and_thank_you_question_update.json')
        hypertrail_response = read_json_file(input_file_path)
        changes = hypertrail_response[:data][:content][:changes][:questions][question_name.to_sym]
        changes[:"show_custom_button.is_enabled"] = %w[false true]
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = 3
        expect(transformed.size).to eq(expected_output)
      end

      it 'update thank you question make question required' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/yes_no_and_thank_you_question_update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes][:questions][:Q_anbv7] = {
          weightage: %w[12 1],
          'labels.values[0]': ['No', 'No - 1'],
          order: %w[ascending descending],
          'labels.values[1]': ['Yes', 'Yes - 1'],
          scoring_enabled: %w[false true]
        }
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = 3
        expect(transformed.size).to eq(expected_output)
      end

      it 'create text and date time question' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/text_and_date_time_question.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/text_and_date_time_question.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'create date time with format as date_time' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/text_and_date_time_question.json')
        hypertrail_response = read_json_file(input_file_path)
        question_hash = hypertrail_response[:data][:survey][:question_details][:questions].detect { |ques| ques[:name] == 'Q_s0htf' }
        question_hash[:type_info][:meta][:question_format] = 'DATE_TIME'
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/data_time_question_create_with_format.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'update text and date time question' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/text_and_date_time_question_update.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_size = 2
        expect(transformed.size).to eq(expected_size)
      end

      it 'create multichoice single and mulitple question ' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/multichoice_single_and_mulitple_answer_create.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/multichoice_single_and_mulitple_answer_create.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'update text question but no key in model changes' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/number_and_message_question_update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes][:questions] = {}
        hypertrail_response[:data][:content][:changes][:questions] = { Q_fnmvs: { dummy: {} } }
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = 2
        expect(transformed.size).to eq(expected_output)
      end

      it 'create multichoice single without Other choices' do
        question_name = 'Q_2gvie'
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/multichoice_single_and_mulitple_answer_create.json')
        hypertrail_response = read_json_file(input_file_path)
        question_hash = hypertrail_response[:data][:survey][:question_details][:questions].detect { |ques| ques[:name] == question_name }
        question_hash[:choices] = [{ id: '1', position: '1', value: 'Choice 1', meta: { translation_id: '61635' } }]
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = 3
        expect(transformed.size).to eq(expected_output)
      end

      it 'create multichoice single without score enable' do
        question_name = 'Q_2gvie'
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/multichoice_single_and_mulitple_answer_create.json')
        hypertrail_response = read_json_file(input_file_path)
        question_hash = hypertrail_response[:data][:survey][:question_details][:questions].detect { |ques| ques[:name] == question_name }
        question_hash[:question_weightage][:scoring_enabled] = false
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = 3
        expect(transformed.size).to eq(expected_output)
      end

      it 'create multichoice multiple without Other choices' do
        question_name = 'Q_qh3zk'
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/multichoice_single_and_mulitple_answer_create.json')
        hypertrail_response = read_json_file(input_file_path)
        question_hash = hypertrail_response[:data][:survey][:question_details][:questions].detect { |ques| ques[:name] == question_name }
        question_hash[:choices] = [{ id: '1', position: '1', value: 'Others', meta: { translation_id: '61635' } }]
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = 3
        expect(transformed.size).to eq(expected_output)
      end

      it 'create multichoice multiple without Other choices and choice delete' do
        question_name = 'Q_qh3zk'
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/multichoice_single_and_mulitple_answer_create.json')
        hypertrail_response = read_json_file(input_file_path)
        question_hash = hypertrail_response[:data][:survey][:question_details][:questions].detect { |ques| ques[:name] == question_name }
        question_hash[:choices] = [{ id: '1', position: '1', value: 'Others', meta: { translation_id: '61635' } }]
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = 3
        expect(transformed.size).to eq(expected_output)
      end

      it 'update multichoice single and mulitple question' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/multichoice_single_and_multiple_answer_update.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/multichoice_single_and_multiple_answer_update.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'update multichoice multiple with choice delete and invalid key' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/multichoice_single_and_multiple_answer_update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes][:questions][:Q_qh3zk][:test] = [1, 2]
        hypertrail_response[:data][:content][:changes][:questions][:Q_qh3zk][:'choices[3]'] = %w[abc def]
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = 3
        expect(transformed.size).to eq(expected_output)
      end

      it 'update multichoice single with display format' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/multichoice_single_and_multiple_answer_update.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes][:questions][:Q_2gvie][:display_format] = %w[LIST DROPDOWN]
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = 3
        expect(transformed.size).to eq(expected_output)
      end

      it 'paragraph question create' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/paragraph_question_create.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = 2
        expect(transformed.size).to eq(expected_output)
      end

      it 'paragraph question update' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/paragraph_question_update.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = 2
        expect(transformed.size).to eq(expected_output)
      end

      it 'verify question add if survey block is not present and prev block is present' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/survey_question_add.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expect(transformed).to eq([['Survey updated'], ['Removed the question <strong>Q1</strong>']])
      end

      it 'verify question add if survey and prev survey block is not present' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/survey_question_add_block.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expect(transformed).to eq([['Survey updated'], ['Removed the question <strong></strong>']])
      end
    end

    context 'survey language' do

      it 'enable language' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/survey_language_enable.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        expected_output << [I18n.t('audit_log.survey.update.survey')]
        expected_output << [I18n.t('audit_log.survey.update.enable_language', name: 'Arabic')]
        expect(transformed).to eq(expected_output)
      end

      it 'disable language' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/survey_language_enable.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:payload_type] = 'survey_language_disable'
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        expected_output << [I18n.t('audit_log.survey.update.survey')]
        expected_output << [I18n.t('audit_log.survey.update.disable_language', name: 'Arabic' )]
        expect(transformed).to eq(expected_output)
      end

      it 'change survey default language' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/survey_default_enable.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        expected_output << [I18n.t('audit_log.survey.update.survey')]
        expected_output << [I18n.t('audit_log.survey.update.default_change', old_val: 'English', new_val: 'Arabic' )]
        expect(transformed).to eq(expected_output)
      end

      it 'disable es-LA spanish latin america language' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/survey_language_enable.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:payload_type] = 'survey_language_disable'
        hypertrail_response[:data][:language] = 'es-LA'
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = []
        expected_output << [I18n.t('audit_log.survey.update.survey')]
        expected_output << [I18n.t('audit_log.survey.update.disable_language', name: 'Spanish (Latin America)' )]
        expect(transformed).to eq(expected_output)
      end
    end

    context 'survey page' do
      it 'create page' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/create_page.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/create_page.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'create page with title and description' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/create_page.json')
        hypertrail_response = read_json_file(input_file_path)
        title = Faker::Lorem.word
        description = Faker::Lorem.word
        page_hash = hypertrail_response[:data][:survey][:pages][0]
        page_hash[:title] = title
        page_hash[:description] = description
        page_hash[:all_ques_required] = true
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_size = 4
        expect(transformed.size).to eq(expected_size)
      end

      it 'update page' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/update_page.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/update_page.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'update page with translation' do
        translated_field_hash = { 'name' => 'Seite', 'title' => 'Titel', 'required' => 'Erforderlich', 'all_questions_required' => 'Erforderlich' }
        allow_any_instance_of(AuditLog::Transformers::Csat::SurveyTranslationHelper).to receive(:translate_field) do |_, key, _|
          translated_field_hash[key]
        end

        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/update_page.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/update_page_with_translation.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'update page all_questions_required to false' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/update_page.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes][:pages][:P_ep6zy][:all_questions_required] = %w[true false]
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        expected_output = 3
        expect(transformed.size).to eq(expected_output)
      end

      it 'update page with invalid changes' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/update_page.json')
        hypertrail_response = read_json_file(input_file_path)
        hypertrail_response[:data][:content][:changes][:questions] = nil
        hypertrail_response[:data][:content][:changes][:pages][:P_ep6zy] = {}
        hypertrail_response[:data][:content][:changes][:pages][:P_ep6zy][:test] = {}
        class_obj = klass.new(hypertrail_response[:data], {})
        class_obj.transform[:changes]
      end
    end

    context 'display logic' do
      it 'add display logic' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/display_logic_create.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/display_logic_create.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'update display logic' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/display_logic_update.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/display_logic_update.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'remove display logic' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/removed_display_logic.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/removed_display_logic.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'add display and skip logic while question addition' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/display_and_skip_logic_create_while_question_add.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/display_and_skip_logic_create_while_question_add.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end
    end

    context 'skip logic' do
      it 'add skip logic' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/skip_logic_create.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/skip_logic_create.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'update skip logic' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/skip_logic_update.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/skip_logic_update.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end

      it 'remove skip logic' do
        input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/removed_skip_logic.json')
        hypertrail_response = read_json_file(input_file_path)
        class_obj = klass.new(hypertrail_response[:data], {})
        transformed = class_obj.transform[:changes]
        output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/removed_skip_logic.json')
        expected_output = read_json_file(output_file_path)
        expect(transformed).to eq(expected_output)
      end
    end

    # TODO: once displat logic changes done we can uncomment below lines
    # context 'display logic' do
    #   it 'add display logic' do
    #     input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/display_logic_create.json')
    #     hypertrail_response = read_json_file(input_file_path)
    #     class_obj = klass.new(hypertrail_response[:data], {})
    #     transformed = class_obj.transform[:changes]
    #     output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/display_logic_create.json')
    #     expected_output = read_json_file(output_file_path)
    #     expect(transformed).to eq(expected_output)
    #   end

    #   it 'add display logic while question addition' do
    #     input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/display_logic_create_while_question_add.json')
    #     hypertrail_response = read_json_file(input_file_path)
    #     class_obj = klass.new(hypertrail_response[:data], {})
    #     transformed = class_obj.transform[:changes]
    #     output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/display_logic_create_while_question_add.json')
    #     expected_output = read_json_file(output_file_path)
    #     expect(transformed).to eq(expected_output)
    #   end

    #   it 'update display logic' do
    #     input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/display_logic_update.json')
    #     hypertrail_response = read_json_file(input_file_path)
    #     class_obj = klass.new(hypertrail_response[:data], {})
    #     transformed = class_obj.transform[:changes]
    #     output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/display_logic_update.json')
    #     expected_output = read_json_file(output_file_path)
    #     expect(transformed).to eq(expected_output)
    #   end

    #   it 'removed display logic' do
    #     input_file_path = Rails.root.join('spec/audit_log/csat/survey/input/removed_display_logic.json')
    #     hypertrail_response = read_json_file(input_file_path)
    #     class_obj = klass.new(hypertrail_response[:data], {})
    #     transformed = class_obj.transform[:changes]
    #     output_file_path = Rails.root.join('spec/audit_log/csat/survey/output/removed_display_logic.json')
    #     expected_output = read_json_file(output_file_path)
    #     expect(transformed).to eq(expected_output)
    #   end
    # end
  end
end
