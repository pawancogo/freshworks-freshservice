# frozen_string_literal: true
module AuditLog
  module Transformers
    module Csat
      module SurveyQuestionsMethods
        include ::Csat::Constants
        include SurveyTranslationHelper
        include DisplayAndSkipLogicMethods

        def added_question_changes(question_name, humanize_questions_changes)
          question_changes = []
          question_hash = find_question_by_name(question_name)
          process_question_by_type(question_name, question_hash, {}, question_changes)
          humanize_questions_changes << question_changes
        end

        def updated_question_changes(state_changes, humanize_questions_changes)
          state_changes.each do |ques_name, ques_change|
            next unless (ques_change.keys - [:next_block, :is_deleted, :deleted]).any?
            question_changes = []
            question_hash = find_question_by_name(ques_name.to_s)
            next unless question_hash
            process_question_by_type(ques_name, question_hash, ques_change, question_changes)
            humanize_questions_changes << question_changes
          end
        end

        def deleted_question_changes(state_changes, humanize_questions_changes)
          question_identifier = get_question_identifier(state_changes[0])
          humanize_questions_changes << Array.wrap(translate('update.question_removed', { name: question_identifier }))
        end

        def process_question_by_type(ques_name, question_hash, ques_changes, question_changes)
          question_type = question_hash.dig(:type_info, :question_type).downcase
          if ques_changes.present? # update question case
            get_common_properties_update(ques_changes, question_hash, question_changes)
            send("process_update_#{question_type}_question", ques_changes, question_hash, question_changes) unless question_type == 'paragraph'
            process_display_logic_crud(question_hash[:name], ques_changes, question_changes)
            process_skip_logic_crud(ques_changes, question_changes)
          else # create question case
            get_common_properties_create(question_hash, question_changes)
            send("process_create_#{question_type}_question", question_hash, question_changes) unless question_type == 'paragraph'
            block_data = block_hash(ques_name)
            question_changes << Array.wrap(translate('update.display_logic.added')) if block_data&.dig(:display_logic).present?
            nav_option = block_data&.dig(:nav_option)
            question_changes << Array.wrap(translate('update.skip_logic.added')) unless %w[NEXT END].include?(nav_option)
          end
        end

        def process_create_thank_you_question(question_hash, question_changes)
          attributes = {
            'show_social_links' => question_hash.dig(:type_info, :meta, :show_social_links, :is_enabled),
            'show_review_links' => question_hash.dig(:type_info, :meta, :show_review_links, :is_enabled),
            'show_custom_button' => question_hash.dig(:type_info, :meta, :show_custom_button, :is_enabled),
            'redirect_url' => question_hash.dig(:type_info, :meta, :redirectUrl),
            'redirect_delay' => question_hash.dig(:type_info, :meta, :redirectDelay),
            'header_text' => RailsFullSanitizer.sanitize(question_hash.dig(:type_info, :header_text)),
            'image_url' => question_hash.dig(:type_info, :meta, :image_url)
          }
          attributes.each do |attr_key, attr_val|
            translated_field = translate_field(attr_key, I18n.locale.to_s)
            field = (attr_key == translated_field) ? THANKYOU_QUESTION_MAPPING[attr_key] : translated_field
            if %w[show_social_links show_review_links show_custom_button].include?(attr_key)
              handle_boolean_update(attr_key, attr_val, THANKYOU_QUESTION_MAPPING, question_changes)
            elsif attr_val.present?
              question_changes << Array.wrap(t('set_attribute', { attribute_name: field, attribute_val: attr_val }))
            end
          end
        end

        def process_update_thank_you_question(ques_changes , question_hash, question_changes)
          ques_changes.each do |key, value|
            case key
            when /^(show_social_links).*is_enabled$/
              handle_boolean_update('show_social_links', value, THANKYOU_QUESTION_MAPPING, question_changes, question_hash)
            when /^(show_review_links).*is_enabled$/
              handle_boolean_update('show_review_links', value, THANKYOU_QUESTION_MAPPING, question_changes, question_hash)
            when /^(show_custom_button).*is_enabled$/
              handle_boolean_update('show_custom_button', value, THANKYOU_QUESTION_MAPPING, question_changes, question_hash)
            when :redirect_url, :redirect_delay, :header_text, :image_url
              process_text_field(key, value, THANKYOU_QUESTION_MAPPING, question_changes)
            end
          end
        end

        def process_text_field(key, value, mapping, changes)
          translated_field = translate_field(key.to_s, I18n.locale.to_s)
          field = (key.to_s == translated_field) ? mapping[key.to_s] : translated_field
          changes << Array.wrap(t('set_attribute', { attribute_name: field, attribute_val: RailsFullSanitizer.sanitize(value[1]) })) and return if value[0].blank?
          changes << (Array.wrap( (value[1].blank? ? t('modify_large_fields', { field: field }) : translate('update.identifier', { name: field, old_val: RailsFullSanitizer.sanitize(value[0]), new_val: RailsFullSanitizer.sanitize(value[1]) })) ))
        end

        def get_use_rating_for_analytics(question_theme)
          dashboards = {
            'CSAT' => CSAT_DASHBOARD,
            'NPS' => NPS_DASHBOARD
          }
          dashboards.fetch(question_theme, RATING_DASHBOARD)
        end

        def process_create_range_question(question_hash, question_changes)
          question_theme = question_hash.dig(:type_info, :question_theme)

          attributes = {
            'type_variant' => question_hash.dig(:type_info, :type_variant),
            'order' => QUESTION_VALUE_MAPPING[question_hash.dig(:type_info, :scale_properties, :order)],
            'preference' => QUESTION_VALUE_MAPPING[question_hash.dig(:type_info, :scale_properties, :labels, :preference)],
            'rating_labels' => (question_hash[:choices] || []).filter_map { |label| label[:value].to_s.presence },
            'type' => question_hash.dig(:type_info, :scale_properties, :button_style, :type),
            'shape' => question_hash.dig(:type_info, :scale_properties, :button_style, :shape),
            'use_rating_for_analytics' => question_hash.dig(:meta, :use_rating_for_analytics),
            'scoring_enabled' => question_hash.dig(:question_weightage, :scoring_enabled),
            'scale_starts_from' => question_hash.dig(:type_info, :scale_properties, :range)[0][:min],
            'point_scale' => question_hash[:choices].size
          }
          customize_attributes_for_range_question(attributes, question_theme)
          process_range_question_attributes(attributes, question_changes, question_theme)
        end

        def customize_attributes_for_range_question(attributes, question_theme)
          attributes.delete('use_rating_for_analytics') # no need to track this attribute
          if question_theme == 'NPS'
            %w[point_scale scoring_enabled type_variant preference].each { |key| attributes.delete(key) }
          elsif question_theme == 'CSAT'
            attributes.delete('scale_starts_from')
          else
            %w[scale_starts_from].each { |key| attributes.delete(key) }
          end

          case attributes['type_variant']
          when 'STAR'
            attributes.delete('order')
            attributes.delete('shape')
          when 'EMOJI'
            attributes.delete('shape')
          end
        end

        def process_range_question_attributes(attributes, question_changes, question_theme)
          attributes.each do |attr_key, attr_val|
            translated_field = translate_field(attr_key, I18n.locale.to_s)
            field = (attr_key == translated_field) ? RANGE_QUESTION_MAPPING[attr_key] : translated_field
            case attr_key
            when 'scoring_enabled'
              handle_boolean_update(attr_key, attr_val, RANGE_QUESTION_MAPPING, question_changes)
            else
              question_changes << ( (attr_key == 'rating_labels') ? get_rating_label_changes(attr_val) : Array.wrap(t('set_attribute', { attribute_name: field, attribute_val: attr_val })) )
            end
          end
        end

        def get_rating_label_changes(labels_array)
          changes = []
          changes << Array.wrap(translate('update.rating_labels'))
          changes += labels_array.map { |label| Array.wrap(label) }
          changes
        end

        def process_update_range_question(ques_changes , question_hash, question_changes)
          ques_changes.each do |key, value|
            case key
            when :preference
              get_preference_changes(value, QUESTION_VALUE_MAPPING, RANGE_QUESTION_MAPPING, question_changes)
            when :rating_labels
              question_changes << get_rating_label_changes(value)
            when :weightage
              get_scoring_changes(question_changes)
            when :point_scale, :type_variant, :type, :shape, :scale_starts_from
              get_old_and_new_change_based_on_mapping(key, value, RANGE_QUESTION_MAPPING, question_changes)
            when :order
              get_order_changes(value, RANGE_QUESTION_MAPPING, QUESTION_VALUE_MAPPING, question_changes)
            when :use_rating_for_analytics, :scoring_enabled
              handle_boolean_update(key, value, RANGE_QUESTION_MAPPING, question_changes, question_hash)
            end
          end
        end

        def handle_boolean_update(key, value, mapping, question_changes, question_hash = {})
          translated_field = translate_field(key.to_s, I18n.locale.to_s)
          field = (key.to_s == translated_field) ? mapping[key.to_s] : translated_field
          field = (key == :use_rating_for_analytics) ? get_use_rating_for_analytics(question_hash.dig(:type_info, :question_theme)) : field
          new_value = value.is_a?(Array) ? value[1] : value
          new_value = new_value.to_bool if new_value.is_a?(String)
          is_enabled = new_value ? 'enabled_property' : 'disabled_property'
          question_changes << Array.wrap(translate("update.#{is_enabled}", { property: field }))
        end

        def get_old_and_new_change_based_on_mapping(key, value, mapping, question_changes)
          translated_field = translate_field(key.to_s, I18n.locale.to_s)
          field = (key.to_s == translated_field) ? mapping[key.to_s] : translated_field
          question_changes << Array.wrap(translate('update.identifier', { name: field, old_val: value[0], new_val: value[1] }))
        end

        def get_preference_changes(value, question_value_mapping, mapping, question_changes)
          value[0] = question_value_mapping[value[0]]
          value[1] = question_value_mapping[value[1]]
          translation_key = 'preference'
          translated_field = translate_field(translation_key, I18n.locale.to_s)
          field = (translation_key == translated_field) ? mapping['preference'] : translated_field
          get_old_and_new_change(field, value, question_changes)
        end

        def get_order_changes(value, mapping, question_value_mapping, question_changes)
          value[0] = question_value_mapping[value[0]]
          value[1] = question_value_mapping[value[1]]
          translation_key = 'order'
          translated_field = translate_field(translation_key, I18n.locale.to_s)
          field = (translation_key == translated_field) ? mapping['order'] : translated_field
          get_old_and_new_change(field, value, question_changes)
        end

        def get_scoring_changes(question_changes)
          translation_key = 'Scoring'
          translated_field = translate_field(translation_key, I18n.locale.to_s)
          field = (translation_key == translated_field) ? translation_key : translated_field
          question_changes << Array.wrap(t('update_large_fields', { field: field }))
        end

        def get_old_and_new_change(key, value, question_changes)
          question_changes << Array.wrap(translate('update.identifier', { name: key, old_val: value[0], new_val: value[1] }))
        end

        def process_create_text_question(question_hash, question_changes)
          text_box_value = question_hash.dig(:type_info, :text_field, :text_type)
          question_changes << Array.wrap(t('set_attribute', { attribute_name: TEXT_QUESTION_MAPPING['text_type'], attribute_val: text_box_value }))
        end

        def process_update_text_question(ques_changes , question_hash, question_changes)
          get_old_and_new_change_based_on_mapping(:text_type, ques_changes[:text_type], TEXT_QUESTION_MAPPING, question_changes) if ques_changes.key?(:text_type)
        end

        def process_create_number_question(question_hash, question_changes)
          allow_decimal = question_hash.dig(:type_info, :number_field, :decimal)
          handle_boolean_update('decimal', allow_decimal, NUMBER_QUESTION_MAPPING, question_changes)
          return unless allow_decimal
          decimal_point = question_hash.dig(:type_info, :number_field, :decimal_point)
          question_changes << Array.wrap(t('set_attribute', { attribute_name: NUMBER_QUESTION_MAPPING['decimal_point'], attribute_val: decimal_point }))
        end

        def process_update_number_question(ques_changes, question_hash, question_changes)
          ques_changes.each do |key, value|
            case key
            when :decimal
              handle_boolean_update(:decimal, value, NUMBER_QUESTION_MAPPING, question_changes)
            when :decimal_point
              get_old_and_new_change_based_on_mapping(:decimal_point, value, NUMBER_QUESTION_MAPPING, question_changes)
            end
          end
        end

        def process_create_date_time_question(question_hash, question_changes)
          excluded_keys = %w[time_zone time_format] if question_hash.dig(:type_info, :meta, :question_format) == 'DATE'
          filtered_mapping = DATE_TIME_QUESTION_MAPPING.except(*excluded_keys.to_a)

          filtered_mapping.each do |attr_key, attr_name|
            attr_val = question_hash.dig(:type_info, :meta, attr_key.to_sym)

            if %w[question_format format].include?(attr_key)
              question_changes << Array.wrap(t('set_attribute', attribute_name: attr_name, attribute_val: attr_val))
            else
              handle_boolean_update(attr_key, attr_val, filtered_mapping, question_changes)
            end
          end
        end

        def process_update_date_time_question(ques_changes , question_hash, question_changes)
          ques_changes.each do |key, value|
            case key
            when :allow_future_date, :time_zone, :time_format
              handle_boolean_update(key, value, DATE_TIME_QUESTION_MAPPING, question_changes, question_hash)
            when :question_format, :format
              get_old_and_new_change_based_on_mapping(key, value, DATE_TIME_QUESTION_MAPPING, question_changes)
            end
          end
        end

        def process_create_boolean_question(question_hash, question_changes)
          attributes = {
            'type_variant' => question_hash.dig(:type_info, :type_variant),
            'preference' => BOOLEAN_QUESTION_VALUE_MAPPING[question_hash.dig(:type_info, :scale_properties, :labels, :preference)],
            'order' => BOOLEAN_QUESTION_VALUE_MAPPING[question_hash.dig(:type_info, :scale_properties, :order)],
            'scoring_enabled' => question_hash.dig(:question_weightage, :scoring_enabled),
            'rating_labels' => question_hash[:choices].select { |label| !label[:value].empty? }.map { |label| label[:value] }
          }
          attributes.each do |attr_key, attr_val|
            translation_key = BOOLEAN_QUESTION_MAPPING[attr_key]
            translated_field = translate_field(attr_key, I18n.locale.to_s)
            field = (attr_key == translated_field) ? translation_key : translated_field

            if attr_key == 'type_variant'
              question_changes << Array.wrap(t('set_attribute', { attribute_name: field, attribute_val: attr_val }))
            elsif attr_key == 'rating_labels'
              question_changes << get_rating_label_changes(attr_val)
            else
              handle_boolean_update(attr_key, attr_val, BOOLEAN_QUESTION_MAPPING, question_changes, question_hash)
            end
          end
        end

        def process_update_boolean_question(ques_changes, question_hash, question_changes)
          ques_changes.each do |key, value|
            case key
            when :preference, :order, :scoring_enabled, :reverse_rating_order
              value[1] = BOOLEAN_QUESTION_VALUE_MAPPING[value[1]]
              handle_boolean_update(key, value, BOOLEAN_QUESTION_MAPPING, question_changes)
            when :type_variant
              get_old_and_new_change_based_on_mapping(key, value, BOOLEAN_QUESTION_MAPPING, question_changes)
            when /^weightage/
              get_scoring_changes(question_changes)
            when :rating_labels
              question_changes << get_rating_label_changes(value)
            end
          end
        end

        def process_create_dropdown_question(question_hash, question_changes)
          all_choices = question_hash[:choices].map { |choice_hash| choice_hash[:value] }
          attributes = {
            'choices' => all_choices.join(', '),
            'scoring_enabled' => question_hash.dig(:question_weightage, :scoring_enabled),
            'display_format' => question_hash.dig(:type_info, :meta, :display_format),
            'othersRequired' =>  question_hash.dig(:type_info, :meta, :othersRequired),
          }

          if question_hash[:choices].any? { |hash| hash.dig(:meta, :is_others) == true }
            DROP_DOWN_QUESTION_MAPPING['other'] = OTHER_CHOICE_DROPDOWN
            attributes['other'] = true
          end

          attributes.each do |attr_key, attr_val|
            field = DROP_DOWN_QUESTION_MAPPING[attr_key]
            if attr_key == 'choices' || attr_key == 'display_format'
              question_changes << Array.wrap(t('set_attribute', { attribute_name: field, attribute_val: attr_val }))
            else
              handle_boolean_update(attr_key, attr_val, DROP_DOWN_QUESTION_MAPPING, question_changes)
            end
          end
        end

        def process_update_dropdown_question(ques_changes, question_hash, question_changes)
          ques_changes.each do |key, value|
            case key
            when /^choices/
              process_question_choices(value, DROP_DOWN_QUESTION_MAPPING, question_changes)
            when :scoring_enabled, :othersRequired
              handle_boolean_update(key, value, DROP_DOWN_QUESTION_MAPPING, question_changes)
            when :display_format
              get_old_and_new_change_based_on_mapping(key, value, DROP_DOWN_QUESTION_MAPPING, question_changes)
            when :weightage
              get_scoring_changes(question_changes)
            end
          end
        end

        def process_create_multi_select_question(question_hash, question_changes)
          all_choices = question_hash[:choices].map { |choice_hash| choice_hash[:value] }

          if all_choices.include?('Others')
            DROP_DOWN_QUESTION_MAPPING['other'] = OTHER_CHOICE_DROPDOWN
            handle_boolean_update('other', true, DROP_DOWN_QUESTION_MAPPING, question_changes)
          end
          question_changes << Array.wrap(t('set_attribute', { attribute_name: 'Choice', attribute_val: all_choices.join(', ') }))
        end

        def process_update_multi_select_question(ques_changes, question_hash, question_changes)
          ques_changes.each do |key, value|
            if key.start_with?('choices')
              process_question_choices(value, DROP_DOWN_QUESTION_MAPPING, question_changes)
            elsif key == :othersRequired
              handle_boolean_update(key, value, DROP_DOWN_QUESTION_MAPPING, question_changes)
            end
          end
        end

        def process_question_choices(value, mapping, question_changes)
          return question_changes << Array.wrap(t('set_attribute', { attribute_name: 'Choice', attribute_val: value[1] })) if value[0].blank?
          value[1].blank? ? question_changes << Array.wrap(t('deletion', { module_name: 'Choice', name: value[0] })) : get_old_and_new_change_based_on_mapping('choices', value, mapping, question_changes)
        end

        def process_create_message_question(question_hash, question_changes)
          question_changes << Array.wrap(t('set_attribute', { attribute_name: MESSAGE_QUESTION_MAPPING['button_text'], attribute_val: question_hash[:type_info][:scale_properties][:labels][:values][0] }))
        end

        def process_update_message_question(ques_changes, question_hash, question_changes)
          return if ques_changes[:rating_labels].blank?
          process_text_field('button_text', ques_changes[:rating_labels], MESSAGE_QUESTION_MAPPING, question_changes)
        end

        def get_common_properties_create(question_hash, question_changes)
          type = (question_hash.dig(:type_info, :question_type) == 'THANK_YOU') ? 'thank_you' : 'question'
          question_identifier = get_question_identifier(question_hash[:name])
          question_changes << Array.wrap(translate("create.#{type}", { name: question_identifier })) if question_identifier
          question_changes << Array.wrap(t('set_attribute', { attribute_name: COMMON_QUESTION_MAPPING['text'], attribute_val: RailsFullSanitizer.sanitize(question_hash[:text]) }))

          return if question_hash.dig(:type_info, :question_type) == 'THANK_YOU'

          question_changes << Array.wrap(t('set_attribute', { attribute_name: COMMON_QUESTION_MAPPING['footer_text'], attribute_val: RailsFullSanitizer.sanitize(question_hash[:type_info][:footer_text]) })) if question_hash[:type_info][:footer_text]
          mandatory = block_hash(question_hash[:name])&.dig(:required)
          handle_boolean_update('required', mandatory, COMMON_QUESTION_MAPPING, question_changes) unless question_hash.dig(:type_info, :question_type) == 'MESSAGE'
          handle_boolean_update('question_hint', question_hash.dig(:type_info, :meta, :question_hint), COMMON_QUESTION_MAPPING, question_changes)
        end

        alias_method :process_create_paragraph_question, :get_common_properties_create

        def get_common_properties_update(ques_changes, question_hash, question_changes)
          identifier = get_question_identifier(question_hash[:name])
          question_changes << Array.wrap(translate('update.question', { name: identifier }))

          ques_changes.each do |attr_key, attr_val|
            field = COMMON_QUESTION_MAPPING[attr_key.to_s]
            next unless field

            case attr_key
            when :title, :text
              question_changes << Array.wrap(translate('update.identifier', { name: field, old_val: attr_val[0], new_val: attr_val[1] }))
            when :footer_text
              process_text_field(attr_key, attr_val, COMMON_QUESTION_MAPPING, question_changes)
            else
              handle_boolean_update(attr_key, attr_val, COMMON_QUESTION_MAPPING, question_changes)
            end
            ques_changes.delete(attr_key)
          end
        end

        alias_method :process_update_paragraph_question, :get_common_properties_update

        def find_question_by_name(name)
          (@entry.dig(:survey, :question_details, :questions) || []).detect { |ques| ques[:name] == name }
        end

        def block_hash(name)
          (@entry.dig(:survey, :blocks) || []).detect { |block| block[:question_name] == name }
        end

        def prev_block_hash(name)
          (@entry.dig(:prev_survey_data, :blocks) || []).detect { |block| block[:question_name] == name }
        end

        def get_question_identifier(name)
          block_hash = block_hash(name)
          block_hash = prev_block_hash(name) if block_hash.nil?
          block_hash&.dig(:title)
        end
      end
    end
  end
end
