# frozen_string_literal: true
module Csat
  module SurveyMigrationHelper
    include FixtureHelper

    def migrate_csat_survey(survey, current_action = 'update')
      begin
        Rails.logger.info "Survey sync start: #{survey.id}"
        initial_questions_details = initial_questions_transformation(survey)
        Rails.logger.info "Initial question details transformation: #{initial_questions_details}"
        intermediate_questions_details = intermediate_questions_transformation(survey, initial_questions_details)
        Rails.logger.info "Intermediate question details transformation: #{intermediate_questions_details}"
        survey_details = survey_detail_transformation(survey)
        survey_payload = final_combined_transformation(survey_details, intermediate_questions_details)
        Rails.logger.info "Final transformed survey payload:: #{survey_payload}"
        request_params =  {
          survey: survey_payload,
          created_at: convert_to_ms(survey.created_at),
          updated_at: convert_to_ms(survey.updated_at)
        }
        migrated_survey = Csat::SurveySandboxService.call(
          action: :create,
          params: request_params
        )
        Rails.logger.info "Response from create survey:: #{migrated_survey}"
        survey_id = migrated_survey['id']
        if survey_id
          # map new survey id to existing survey
          survey.config[:survey_migrated_info] = { survey_id: survey_id }
          survey.update_columns(config: survey.config)

          # although consumer creates instance configuration, it'll be too late,
          # trigger might be created without survey dependency, hence create it right after survey creation.
          survey_object = ::Dynamic::Csat::Survey.new(id: survey_id, config: migrated_survey)
          survey_object.populate_configuration

          upload_logo_thankyou_image(migrated_survey, survey)
          Csat::SurveySandboxService.call(action: :activate, params: { survey_id: survey_id }) if survey_payload[:state] == 'ACTIVE'

          # update created_at and updated_at
          update_created_and_updated_at(survey, survey_id, current_action)
          migrate_csat_survey_trigger(survey, migrated_survey, survey_payload) if survey_questions_present?(survey)
        end
      rescue => e
        Rails.logger.error "Error migrating survey: #{survey.id} #{e.message}"
      end
    end

    def update_survey_migration_sync(survey_id, workspace_id)
      response = Csat::SurveyService.call(action: :show, params: { survey_id: survey_id, workspace_id: workspace_id })
      return unless response.key?(:survey)
      migrated_survey = response[:survey].except('id')
      migrated_survey['meta']['product_meta'] = (migrated_survey['meta']['product_meta'] || {}).merge(migration_sync: true)
      request_params = { survey: migrated_survey, survey_id: survey_id, workspace_id: workspace_id }
      Csat::SurveySandboxService.call(action: :update, params: request_params)
    end

    private

    def survey_questions_present?(survey)
      survey.survey_questions.present? || (survey.survey_questions.blank? && survey.config[:thanks_msg].present?)
    end

    def update_created_and_updated_at(survey, survey_id, current_action = 'update')
      response = Csat::SurveyService.call(action: :show, params: { survey_id: survey_id })
      return unless response.key?(:survey)
      migrated_survey = response[:survey].except('id')
      migrated_survey.dig('meta', 'product_meta')&.delete('migration_sync')
      request_params = {
        survey: migrated_survey,
        survey_id: survey_id,
        created_at: convert_to_ms(survey.created_at),
        updated_at: convert_to_ms(survey.updated_at)
      }
      Csat::SurveySandboxService.call(action: :pause, params: { survey_id: survey_id }) if !survey.active && (!current_action.eql?('create') || survey_questions_present?(survey))
      Csat::SurveySandboxService.call(action: :update, params: request_params)
    end

    def upload_logo_thankyou_image(migrated_survey, survey)
      begin
        upload_survey_images(migrated_survey['id'])
        return if survey.thanks_img.blank?
        thank_you_question = migrated_survey.dig('question_details', 'questions')&.detect { |q| q['name'] == 'TY_0' }
        return unless thank_you_question
        filename = survey.thanks_img.content_file_name
        response_target = Rails.root.join('tmp', "#{filename}").to_s
        CloudAdapter::Storage.download_object_to_disk(survey.thanks_img.content.path, survey.thanks_img.content.bucket_name, response_target)
        thank_you_question_id = thank_you_question['id']
        file = Faraday::UploadIO.new(response_target, MIME::Types.type_for(filename).first.content_type, filename)
        result = Csat::SurveyService.call(action: :survey_question_upload_image, params: { survey_id: migrated_survey['id'], question_id: thank_you_question_id, image_file: file })
        Rails.logger.info "Failed to upload survey thanks image:: #{survey.id} #{survey.thanks_img.id}" and return unless result.key?(:image_url)
        thank_you_question['type_info']['meta'] = result
        Csat::SurveyService.call(action: :survey_question_update, params: { survey_id: migrated_survey['id'], question_id: thank_you_question_id, question: thank_you_question })
      rescue => e
        Rails.logger.error "Error uploading logo or thank you image in survey: #{survey.id} #{e.message}"
      ensure
        remove_response_target_file(response_target)
      end
    end

    def remove_response_target_file(response_target)
      File.delete(response_target) if File.exist?(response_target.to_s)
    end

    def convert_to_ms(date)
      (date.to_f * 1000 + 1).to_i
    end

    def generate_multichoice_ques_choices(question_details)
      choices = []
      dependent_blocks = []
      display_logics = []
      choices_details = question_details[:choices_details]
      product_meta_choices = {}
      choices_details[:choices].each do |key, choice|
        choices << {
          id: choice[:pos].to_s,
          position: choice[:pos].to_s,
          value: choice[:value],
          meta: {
            is_others: false,
            is_deleted: false
          }
        }
        product_meta_choices[choice[:pos].to_s] = key
      end
      choices_details[:jump_logic].each_with_index { |jump_logic, index| dependent_blocks << jump_logic.merge({ order: index + 1 }) } if choices_details[:is_jump_logic_configured]
      loc_order = 0
      question_details[:display_logic].each do |_position, d_logic|
        display_logics << {
          order: loc_order += 1,
          operator: d_logic[:operator],
          expected_value: d_logic[:ques_value].presence,
          display_type: d_logic[:type],
          logic_type: 'BASED_ON_ANSWER',
          based_on_question_name: d_logic[:ques_name],
          sub_type: d_logic[:sub_type]
        }
      end
      unless choices_details[:is_jump_logic_configured]
        dependent_blocks << {
          condition_type: 'ALL',
          next_block: choices_details[:default_next_block]
        }
      end
      [choices, dependent_blocks, display_logics, product_meta_choices]
    end

    def compute_question_weightage_label(ques_details)
      sorted_choice = ques_details[:choices_details][:choices].sort_by { |_, choice| choice[:pos] }
      question_weightage =
        if ques_details[:score_enabled]
          {
            "weightage": sorted_choice.each_with_object({}) { |(_, choice), choices_hash| choices_hash[choice[:pos].to_s] = choice[:rating] },
            "scoring_enabled": true
          }
        else
          { "scoring_enabled": false }
        end
      [question_weightage, sorted_choice.map { |_, choice| choice[:value] }]
    end

    def compute_rating_question_weightage_label(ques_details)
      if ques_details[:score_enabled]
        sorted_choice = ques_details[:choices_details][:choices].sort_by { |_, choice| choice[:rating] }
      else
        sorted_choice = ques_details[:choices_details][:choices].sort_by { |_, choice| choice[:pos] }
      end
      question_weightage =
        if ques_details[:score_enabled]
          {
            "weightage": sorted_choice.each_with_index.with_object({}) { |((_, choice), index), choices_hash| choices_hash[(index + 1).to_s] = choice[:rating] },
            "scoring_enabled": true
          }
        else
          { "scoring_enabled": false }
        end
      [question_weightage, sorted_choice.map { |_, choice| choice[:value] }]
    end

    def new_text_block(_csat_ques_id, ques_details)
      text, name, ques_order, is_required, question_id = ques_details.values_at(:text, :name, :position, :required, :question_id)
      _choices, dependent_blocks, display_logics, product_meta_choices = generate_multichoice_ques_choices(ques_details)
      {
        block: {
          "name": "B#{ques_order}",
          "title": "Question#{ques_order}",
          "order": ques_order,
          "required": is_required,
          "is_deleted": false,
          "question_name": name,
          "display_logic": display_logics.presence,
          "display_logic_operator": 'OR',
          "nav_option":  ques_details[:block_nav_option]
        },
        question: {
          "text": text,
          "name": name,
          "deleted": false,
          "required": is_required,
          "type_info": {
            "question_type": 'PARAGRAPH',
            "comment": false,
            "driver": ques_order == 1,
            "question_comment": false,
            "question_comment_required": false,
            "type_variant": 'TEXT'
          },
          "dependent_blocks": dependent_blocks
        },
        meta: {
          "choices": product_meta_choices,
          "question_id": question_id
        }
      }
    end

    def new_rating_emoji_block(_csat_ques_id, ques_details)
      text, name, ques_order, is_required, question_id = ques_details.values_at(:text, :name, :position, :required, :question_id)
      _choices, dependent_blocks, display_logics, product_meta_choices = generate_multichoice_ques_choices(ques_details)
      question_weightage, label_value = compute_rating_question_weightage_label(ques_details)
      label_value = label_value.reverse if !ques_details[:score_enabled] && ques_details[:scale_order].eql?('descending')
      {
        block: {
          "name": "B#{ques_order}",
          "title": "Question#{ques_order}",
          "order": ques_order,
          "required": is_required,
          "is_deleted": false,
          "question_name": name,
          "display_logic": display_logics.presence,
          "display_logic_operator": 'OR',
          "nav_option":  ques_details[:block_nav_option]
        },
        question: {
          "text": text,
          "name": name,
          "deleted": false,
          "required": is_required,
          "question_weightage": question_weightage,
          "type_info": {
            "question_type": 'RANGE',
            "comment": false,
            "driver": ques_order == 1,
            "question_comment": false,
            "question_comment_required": false,
            "type_variant": 'EMOJI',
            "scale_properties": {
              order: ques_details[:scale_order],
              range: MigrationConstants::S_SCALE_RANGE[ques_details[:choices_details][:choices].size],
              button_style: {
                shape: 'curved',
                type: 'standard'
              },
              labels: {
                'preference': 'all',
                'values': label_value
              }
            }
          },
          "dependent_blocks": dependent_blocks
        },
        meta: {
          "choices": product_meta_choices,
          "question_id": question_id
        }
      }
    end

    def new_rating_star_block(_csat_ques_id, ques_details)
      text, name, ques_order, is_required, question_id = ques_details.values_at(:text, :name, :position, :required, :question_id)
      _choices, dependent_blocks, display_logics, product_meta_choices = generate_multichoice_ques_choices(ques_details)
      question_weightage, label_value = compute_question_weightage_label(ques_details)

      {
        block: {
          "name": "B#{ques_order}",
          "title": "Question#{ques_order}",
          "order": ques_order,
          "required": is_required,
          "is_deleted": false,
          "question_name": name,
          "display_logic": display_logics.presence,
          "display_logic_operator": 'OR',
          "nav_option":  ques_details[:block_nav_option]
        },
        question: {
          "text": text,
          "name": name,
          "deleted": false,
          "required": is_required,
          "question_weightage": question_weightage,
          "type_info": {
            "question_type": 'RANGE',
            "comment": false,
            "driver": ques_order == 1,
            "question_comment": false,
            "question_comment_required": false,
            "type_variant": 'STAR',
            "scale_properties": {
              order: ques_details[:scale_order],
              range: MigrationConstants::S_SCALE_RANGE[ques_details[:choices_details][:choices].size],
              button_style: {
                shape: 'curved',
                type: 'highlighted'
              },
              labels: {
                'preference': 'all',
                'values': label_value
              }
            },
          },
          "dependent_blocks": dependent_blocks
        },
        meta: {
          "choices": product_meta_choices,
          "question_id": question_id
        }
      }
    end

    def new_multichoice_block(_csat_ques_id, ques_details)
      Rails.logger.info "Question details: #{ques_details}"
      text, name, ques_order, is_required, question_id = ques_details.values_at(:text, :name, :position, :required, :question_id)
      choices, dependent_blocks, display_logics, product_meta_choices = generate_multichoice_ques_choices(ques_details)
      question_weightage, _label_value = compute_question_weightage_label(ques_details)
      {
        block: {
          "name": "B#{ques_order}",
          "title": "Question#{ques_order}",
          "order": ques_order,
          "required": is_required,
          "is_deleted": false,
          "question_name": name,
          "display_logic": display_logics.presence,
          "display_logic_operator": 'OR',
          "nav_option":  ques_details[:block_nav_option]
        },
        question: {
          "text": text,
          "name": name,
          "deleted": false,
          "required": is_required,
          "question_weightage": question_weightage,
          "type_info": {
            "question_type": 'DROPDOWN',
            "comment": false,
            "driver": ques_order == 1,
            "type_variant": 'TEXT',
            "scale_properties": nil,
            "meta": {
              "display_format": 'LIST'
            }
          },
          "dependent_blocks": dependent_blocks,
          "choices": choices
        },
        meta: {
          "choices": product_meta_choices,
          "question_id": question_id
        }
      }
    end

    def new_thank_you_block(thanks_msg, thanks_img, order)
      {
        block: {
          name: 'TY',
          title: 'Thank you',
          order: order,
          required: false,
          is_deleted: false,
          question_name: 'TY_0',
          display_logic: nil,
          "nav_option":  'END'
        },
        question: {
          text: thanks_msg,
          required: false, # TY question cant be made mandatory in CSAT
          deleted: false,
          name: 'TY_0',
          type_info: {
            question_type: 'THANK_YOU',
            footer_text: nil,
            header_text: '',
            driver: false,
            comment: false,
            question_comment: false,
            question_comment_required: false
          }
        }
      }
    end

    def new_survey_block(survey_details)
      {
        meta: {
          survey_layout: 'card',
          header_alignment: 'center',
          created_by: survey_details[:created_by],
          updated_by: survey_details[:updated_by],
          branch_separate_page: false,
          created_at: format_date(survey_details[:created_at]),
          progress_bar: true,
          scoring_configuration: {
            is_advanced_scoring_enabled: true,
            score_range: [
              { id: '1', label: 'negative', max: 40, min: 0 },
              { id: '2', label: 'neutral', max: 60, min: 41 },
              { id: '3', label: 'positive', max: 100, min: 61 }
            ]
          },
          show_survey_logo: true,
          product_meta: {
            survey_id: survey_details[:id]
          }
        },
        name: survey_details[:name],
        header_message: 'Thank you for your time. This survey should take under a minute to complete.',
        desc: '',
        prompt_settings: nil,
        state: survey_details[:state],
        type: 'NONE',
        is_template: false,
        workspace_id: survey_details[:workspace_id],
        account_id: survey_details[:account_id],
        blocks: [],
        created_by: survey_details[:created_by],
        updated_by: survey_details[:updated_by],
        created_at: format_date(survey_details[:created_at]),
        updated_at: format_date(survey_details[:updated_at]),
        question_details: {
          questions: []
        },
        theme: { palette: construct_branding_details },
        ui_branding: { name: portal.name }
      }
    end

    def survey_detail_transformation(survey)
      {
        name: survey.name,
        account_id: survey.account_id,
        state: survey.active ? 'ACTIVE' : 'PAUSE',
        created_by: survey.user_id,
        updated_by: survey.user_id,
        created_at: survey.created_at,
        updated_at: survey.updated_at,
        workspace_id: survey.workspace_id,
        thanks_img: survey.config[:thanks_img],
        thanks_msg: survey.config[:thanks_msg].presence,
        id: survey.id
      }
    end

    def construct_text_choice_details(choices_details, question, csat_type)
      emojis = Set.new
      choices_details[:choices] = question.survey_question_choices.each_with_object({}) do |choice, choices_hash|
        emojis.add(choice.emoticon) if choice.emoticon
        choices_hash[choice.id] = {
          value: csat_type.eql?('single_select_emoji') ? "#{MigrationConstants::S_EMOJI_ICON[choice.emoticon]} #{choice.option}" : choice.option,
          pos: ((csat_type == 'rating_star') ? choice.option : choice.position),
          rating: choice.rating,
          emoji_icon: MigrationConstants::S_EMOJI_ICON[question.emoticon]
        }
      end
      return unless csat_type == 'rating_emoji'
      ordered_emojis = emojis.to_a
      choices_details[:scale_order] = ([101, 102].include?(ordered_emojis.first) || [301, 302].include?(ordered_emojis.last)) ? 'descending' : 'ascending'
    end

    def initial_questions_transformation(survey)
      questions = {}
      last_survey_question_id = 0
      survey_questions = survey.survey_questions
      if survey_questions.present?
        survey_questions.each do |question|
          csat_type = ::SurveyConstants::QUESTION_TYPE[question.question_type]
          csat_type = (question.survey_question_choices.size > 2) ? 'rating_emoji' : 'single_select_emoji' if csat_type == 'single_select' && question.emoticon
          choices_details = {
            is_jump_logic_configured: false,
            default_next_block: "B#{question.position + 1}"
          }
          construct_text_choice_details(choices_details, question, csat_type) if csat_type != 'text'
          questions[question.id] = {
            text: question.question,
            name: "Q_name_#{question.id}",
            position: question.position,
            required: question.mandatory,
            score_enabled: question.score,
            emoji_enabled: question.emoticon,
            csat_type: csat_type,
            choices_details: choices_details,
            scale_order: choices_details[:scale_order],
            display_logic: {},
            question_id: question.id
          }
          last_survey_question_id = question.id
          Rails.logger.info "Question conversion: #{question.position} -- #{csat_type} -- #{question.question}"
        end
        questions[last_survey_question_id][:choices_details][:default_next_block] = 'TY'
      end
      questions
    end

    def intermediate_questions_transformation(survey, questions)
      rule_data = survey.config[:rule_data]
      return questions if rule_data.blank?

      rule_data.each_with_index do |rule, index|
        rule.to_h.symbolize_keys!
        condition = rule[:condition].first
        cond_operator = ::SurveyConstants::RULES_CONDITION_OPERATORS[condition[:operator]]
        csat_cond_ques_id = condition[:name].to_i
        csat_cond_question = questions[csat_cond_ques_id]
        csat_cond_ques_choice_values = condition[:value].is_a?(Array) ? condition[:value] : [condition[:value]]
        csat_question_choices = csat_cond_question[:choices_details][:choices]
        rule[:action].each do |action|
          action_type = ::SurveyConstants::RULES_ACTION_OPERATORS[action[:name]]
          csat_action_question_id = action[:value].to_i
          is_rating_question = %w[rating_star rating_emoji].include?(csat_cond_question[:csat_type])
          if csat_action_question_id.to_i < csat_cond_ques_id.to_i
            Rails.logger.info "SKIP RULE CONDITION: CONDITION QUESTION: #{csat_cond_ques_id} ACTION QUESTION: #{csat_action_question_id}"
            next
          end
          case action_type
          when 'hide', 'show'
            questions[csat_action_question_id][:display_logic][index] = {
              type: MigrationConstants::S_ACTION_MAPPING[action_type],
              ques_name: "Q_name_#{csat_cond_ques_id}",
              operator: MigrationConstants::S_DISPLAY_OPERATOR_MAPPING[cond_operator],
              ques_value: csat_cond_ques_choice_values.compact.map { |choice_id| csat_question_choices[choice_id.to_i][:pos].to_s },
              sub_type: is_rating_question ? 'RATING' : nil
            }
          when 'jump_to'
            update_jump_logic_details_for_questions(questions, csat_cond_ques_id, cond_operator, csat_cond_ques_choice_values, csat_question_choices, csat_action_question_id, is_rating_question)
          end
        end
      end
      questions
    end

    def update_jump_logic_details_for_questions(questions, csat_cond_ques_id, cond_operator, csat_cond_ques_choice_values, csat_question_choices, csat_action_question_id, is_rating_question)
      questions[csat_cond_ques_id.to_i][:choices_details][:is_jump_logic_configured] = true
      questions[csat_cond_ques_id.to_i][:choices_details][:jump_logic] ||= []
      case cond_operator
      when 'is', 'includes', 'is_not', 'does_not_include'
        questions[csat_cond_ques_id.to_i][:choices_details][:jump_logic] << {
          sub_type: is_rating_question ? 'RATING' : nil,
          operator: MigrationConstants::S_DISPLAY_OPERATOR_MAPPING[cond_operator],
          values: fetch_jump_to_condition_values(csat_cond_ques_choice_values, csat_question_choices),
          choice_id: is_rating_question ? nil : fetch_jump_to_condition_choice_ids(csat_cond_ques_choice_values, csat_question_choices),
          next_block: "B#{questions[csat_action_question_id][:position]}"
        }
      else
        questions[csat_cond_ques_id.to_i][:choices_details][:jump_logic] << {
          sub_type: is_rating_question ? 'RATING' : nil,
          operator: MigrationConstants::S_DISPLAY_OPERATOR_MAPPING[cond_operator],
          next_block: "B#{questions[csat_action_question_id][:position]}"
        }
      end
    end

    def fetch_jump_to_condition_values(csat_cond_ques_choice_values, csat_question_choices)
      csat_cond_ques_choice_values.each_with_object([]) do |choice_id, result|
        result << csat_question_choices[choice_id.to_i][:pos].to_s
      end
    end

    def fetch_jump_to_condition_choice_ids(csat_cond_ques_choice_values, csat_question_choices)
      csat_cond_ques_choice_values.each_with_object([]) do |choice_id, result|
        result << csat_question_choices[choice_id.to_i][:pos].to_s
      end
    end

    def final_combined_transformation(survey_details, questions)
      survey_payload = new_survey_block(survey_details)
      product_questions = {}
      construct_question_transformation(survey_payload, survey_details, questions, product_questions)
      # TY question is always the last question in CSAT and has no custom ordering
      thanks_msg = survey_details[:thanks_msg] || 'Thank you'
      ty_ques_details = new_thank_you_block(thanks_msg, survey_details[:thanks_img], questions.size + 1)
      survey_payload[:blocks] << ty_ques_details[:block]
      survey_payload[:question_details][:questions] << ty_ques_details[:question]
      survey_payload[:meta][:product_meta][:question_hash] = product_questions if product_questions.present?
      survey_payload[:meta][:product_meta][:migration_sync] = true
      survey_payload
    end

    def construct_question_transformation(survey_payload, survey_details, questions, product_questions)
      questions.each do |csat_ques_id, ques_details|
        ques_details[:block_nav_option] =
          if ques_details.dig(:choices_details, :is_jump_logic_configured)
            'BASED_ON_CONDITION'
          else
            'NEXT'
          end
        Rails.logger.info "Block : #{ques_details[:name]} -- #{ques_details[:csat_type]}-- #{ques_details[:block_nav_option]}"
        computed_details =
          case ques_details[:csat_type]
          when 'single_select'
            new_multichoice_block(csat_ques_id, ques_details)
          when 'single_select_emoji'
            new_multichoice_block(csat_ques_id, ques_details)
          when 'rating_emoji'
            new_rating_emoji_block(csat_ques_id, ques_details)
          when 'rating_star'
            new_rating_star_block(csat_ques_id, ques_details)
          else
            new_text_block(csat_ques_id, ques_details)
          end
        survey_payload[:blocks] << computed_details[:block]
        survey_payload[:question_details][:questions] << computed_details[:question]
        question_map = { id: computed_details.dig(:meta, :question_id) }
        question_map[:choices_hash] = computed_details[:meta][:choices] if computed_details.dig(:meta, :choices).present?
        product_questions[computed_details[:question][:name]] = question_map
      end
    end

    def format_date(datetime)
      datetime.utc.strftime('%Y-%m-%dT%H:%M:%S.%LZ')
    end
  end
end
