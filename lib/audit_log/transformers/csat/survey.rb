# frozen_string_literal: true

module AuditLog
  module Transformers
    module Csat
      class Survey < AuditLog::Transformers::Base
        include SurveyQuestionsMethods
        include SurveyTranslationHelper

        attr_reader :survey

        def initialize(entry, options = {})
          @entry = entry || {}
          @actor = entry[:actor]
          @workspace_logo = options[:workspace_logo] || {}
          @workspace_id = entry.dig(:survey, :workspace_id) || ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          @payload_type = @entry[:payload_type]
          @survey = @entry[:survey]
          @freshworks_agent_ids = options[:freshworks_agent_ids] || []
          updating_action_based_on_payload
        end

        def transform
          return unless csat_survey_serv_enabled? && model_changes_present?
          content = @entry[:content] || {}
          properties = content[:properties] || {}
          description_changes = transform_description
          return if description_changes.blank?
          data = {
            time: audit_time,
            actor_type: @actor[:type].to_i,
            actor_id: @actor[:id],
            actor_name: get_user_name(@entry[:actor][:id]),
            object_type: object_type(content),
            object_id: audit_object_id,
            action: action_name,
            ip_address: ip_address(properties),
            changes: description_changes,
            object_name: object_name,
            color_flag: get_color,
            workspace: workspace_obj(properties),
            is_object_linkable: object_linkable?,
            freshworks_support_label: freshworks_support_label
          }
          return data
        end

        def audit_time
          return super if LANGUAGE_CRUD_PAYLOAD.include?(@payload_type)
          formated_date(Time.zone.at(@entry[:timestamp].to_i / 1000000.0), {include_year: true})
        end

        def get_workspace_id(properties)
          @workspace_id
        end

        def ip_address(properties)
          fill_system(@entry[:ip_address], properties, false)
        end

        def audit_object_id
          return @entry[:survey][:id] unless LANGUAGE_CRUD_PAYLOAD.include?(@payload_type)
          @entry[:survey_id]
        end

        def object_name
          return @entry[:survey][:name] unless LANGUAGE_CRUD_PAYLOAD.include?(@payload_type)
          @entry[:survey_name]
        end

        def transform_description
          humanize_state_changes(@action.to_sym, @entry[:content][:changes])
        end

        private

        def csat_survey_serv_enabled?
          ::Account.current.csat_survey_serv? && ::Account.current.itsm_csat_audit_logs?
        end

        def get_user_name(user_id)
          user = ::Account.current.all_users.find_by(id: user_id)
          return I18n.t('audit_log.jolt_common.description.forgotten_user') if user.nil?
          return I18n.t('audit_log.transformer.system') if user.system_user?
          user.name
        end

        def model_changes_present?
          return false if migrated_survey?
          return true if action == 'destroy' || action == 'create' || @payload_type == 'survey_state_change'
          @entry[:content][:changes].present?
        end

        def migrated_survey?
          [
            @entry[:survey]&.dig(:meta, :product_meta, :migration_sync),
            @entry[:prev_survey_data]&.dig(:meta, :product_meta, :migration_sync),
            @entry[:survey]&.dig(:is_template)
          ].any?
        end

        def updating_action_based_on_payload
          @action = LANGUAGE_CRUD_PAYLOAD.include?(@payload_type) ? 'update' : @entry[:action]
        end

        def translate(key, options = {})
          I18n.t("audit_log.survey.#{key}", **options)
        end

        def t(key, options = {})
          I18n.t("audit_log.jolt_common.description.#{key}", **options)
        end

        def humanize_state_changes(action, changes)
          humanize_state_changes = []
          if action == :update && @payload_type != 'survey_state_change'
            humanize_state_changes << Array.wrap(translate('update.survey'))
            get_state_changes(action, changes, humanize_state_changes)
          else
            process_property_without_model_change(humanize_state_changes)
          end
          humanize_state_changes
        end

        def get_state_changes(action, changes, humanize_state_changes)
          humanize_questions_changes = []
          humanize_survey_design_changes = []
          humanize_survey_action_changes = []

          changes.each do |key, state_changes|
            case key
            when :name
              name_changes(state_changes, humanize_state_changes)
            when :description
              description_changes(humanize_state_changes)
            when :progress_bar
              progress_bar_changes(state_changes, humanize_state_changes)
            when :scoring
              process_score_changes(humanize_state_changes)
            when :language
              language_changes(state_changes, humanize_state_changes)
            when /^added_question/
              added_question_changes(state_changes[1], humanize_questions_changes)
            when :questions
              updated_question_changes(state_changes, humanize_questions_changes)
            when /^deleted_questions/
              deleted_question_changes(state_changes, humanize_questions_changes)
            when /^pages/, /^added_pages/
              process_pages_changes(key, state_changes, humanize_state_changes)
            when ->(k) { SURVEY_DESIGN_SETTING_MAPPING.key?(k.to_s) }
              process_survey_design_setting(key, state_changes, humanize_survey_design_changes)
            when ->(k) { SURVEY_ACTION_BUTTON_PROPERTIES_MAPPING.key?(k.to_s) }
              process_survey_action_buttons(key, state_changes, humanize_survey_action_changes)
            end
          end
          update_humanize_state_changes(humanize_state_changes, humanize_questions_changes, humanize_survey_design_changes, humanize_survey_action_changes)
        end

        def update_humanize_state_changes(humanize_state_changes, humanize_questions_changes, humanize_survey_design_changes, humanize_survey_action_changes)
          humanize_state_changes.concat(humanize_questions_changes) if humanize_questions_changes.present?

          if humanize_survey_design_changes.present?
            humanize_survey_design_changes.unshift([translate('update.design_setting')])
            humanize_state_changes << humanize_survey_design_changes
          end

          return if humanize_survey_action_changes.blank?
          humanize_survey_action_changes.unshift([translate('update.action_button')])
          humanize_state_changes << humanize_survey_action_changes
        end

        def process_pages_changes(key, state_changes, humanize_state_changes)
          if key.to_s.start_with?('added_pages')
            humanize_state_changes << handle_added_pages(state_changes[1])
          else
            state_changes.each { | page_id, page_change| handle_updated_pages(page_id, page_change, humanize_state_changes) }
          end
        end

        def handle_added_pages(page_name)
          page_changes = []
          page_info = @entry.dig(:survey, :pages).detect { |page| page[:name] == page_name && page[:is_deleted] == false }
          page_changes << Array.wrap(translate('create.page', { name: page_name }))

          page_changes << Array.wrap(t('set_attribute', { attribute_name: PAGE_MAPPING['title'], attribute_val: page_info[:title] })) if page_info[:title].present?
          page_changes << Array.wrap(translate('create.description', { val: survey[:desc] })) if page_info[:description].present?
          page_changes << ( page_info[:all_ques_required] ? Array.wrap(translate('update.enabled_property', { property: PAGE_MAPPING['all_questions_required'] })) : Array.wrap(translate('update.disabled_property', { property: PAGE_MAPPING['all_questions_required'] })) )
          page_changes
        end

        def handle_updated_pages(page_id, page_change, humanize_state_changes)
          page_changes = []
          page_info = @entry.dig(:survey, :pages).detect { |page| page[:page_id] == page_id.to_s }
          page_change.each do |key, value|
            case key
            when :name, :title
              process_text_field(key, value, PAGE_MAPPING, page_changes)
            when :description
              page_changes << Array.wrap(translate('update.description'))
            when :deleted
              page_changes << Array.wrap(translate('update.page_removed', { name: page_info[:name] }))
            when :all_questions_required
              page_changes << ((page_change[key.to_sym][1] == 'true') ? Array.wrap(translate('update.enabled_property', { property: PAGE_MAPPING['all_questions_required'] })) : Array.wrap(translate('update.disabled_property', { property: PAGE_MAPPING['all_questions_required'] })))
            end
          end
          return if page_changes.blank?
          page_changes.insert(0, Array.wrap(translate('update.page', { name: page_info[:name] })))
          humanize_state_changes << page_changes
        end

        def process_property_without_model_change(humanize_state_changes)
          case @payload_type
          when 'survey_deleted'
            humanize_state_changes << Array.wrap(translate("destroy.name"))
          when 'survey_state_change'
            survey_state_changes(humanize_state_changes)
          when 'survey_created'
            humanize_state_changes << Array.wrap(translate("#{action}.name", { val: survey[:name] }))
            humanize_state_changes << Array.wrap(translate('create.description', { val: survey[:desc] })) if survey[:desc].present?
            process_added_questions(humanize_state_changes)
          end
        end

        def process_added_questions(humanize_state_changes)
          humanize_questions_changes = survey[:question_details][:questions].each_with_object([]) do |question, changes|
            added_question_changes(question[:name], changes)
          end
          humanize_state_changes.concat(humanize_questions_changes)
        end

        def name_changes(state_change, humanize_state_changes)
          humanize_state_changes << Array.wrap(translate('update.name', {old_val: state_change[0], new_val: state_change[1] }))
        end

        def description_changes(humanize_state_changes)
          humanize_state_changes << Array.wrap(translate('update.description'))
        end

        def progress_bar_changes(state_change, humanize_state_changes)
          attr_key = 'progress_bar'
          translated_field = translate_field(attr_key, I18n.locale.to_s)
          field = (attr_key == translated_field) ? SURVEY_PROPERTIES[attr_key] : translated_field
          transformed_key = (state_change[1] == 'true') ? 'update.enabled_property' : 'update.disabled_property'
          humanize_state_changes << Array.wrap(translate(transformed_key, { property: field }))
        end

        def process_score_changes(humanize_state_changes)
          attr_key = 'scoring'
          translated_field = translate_field(attr_key, I18n.locale.to_s)
          field = (attr_key == translated_field) ? SURVEY_PROPERTIES[attr_key] : translated_field
          humanize_state_changes << Array.wrap(t('modify_large_fields', { field: field }))
        end

        def language_changes(state_changes, humanize_state_changes)
          current_language = get_language_name(@entry[:language])
          if @payload_type == 'survey_default_language_update'
            old_lang = get_language_name(state_changes[0])
            new_lang = get_language_name(state_changes[1])
            humanize_state_changes << Array.wrap(translate('update.default_change', { old_val: old_lang, new_val: new_lang }))
          elsif @payload_type == 'survey_language_enable'
            humanize_state_changes << Array.wrap(translate('update.enable_language', { name: current_language }))
          else
            humanize_state_changes << Array.wrap(translate('update.disable_language', { name: current_language }))
          end
        end

        def get_language_name(language_code)
          lang_code = language_code.split('-')
          language_code = lang_code[0].downcase + '-' + lang_code[1].upcase if lang_code.size == 2
          Language.by_code(language_code).name
        end

        def survey_state_changes(humanize_state_changes)
          state_change = if @entry[:prev_survey_data].blank?
            'update.pause'
          elsif @entry[:prev_survey_data][:state] != @entry[:survey][:state]
            'update.activate'
          end
          humanize_state_changes << Array.wrap(translate(state_change)) if state_change
        end

        def process_survey_action_buttons(key, state_changes, humanize_survey_action_changes)
          process_text_field(key, state_changes, SURVEY_ACTION_BUTTON_PROPERTIES_MAPPING, humanize_survey_action_changes)
        end

        def process_survey_design_setting(key, state_changes, humanize_survey_design_changes)
          field_name = SURVEY_DESIGN_SETTING_MAPPING[key.to_s]
          case key
          when :show_logo, :branch_separate_page
            humanize_survey_design_changes << ((state_changes[1] == 'enabled' || state_changes[1] == 'true') ? Array.wrap(translate('update.enabled_property', { property: field_name })) : Array.wrap(translate('update.disabled_property', { property: field_name })))
          when :header_alignment, :survey_layout, :survey_title, :logo, :favicon, :survey_background
            process_text_field(key, state_changes, SURVEY_DESIGN_SETTING_MAPPING, humanize_survey_design_changes)
          else # :question_mobile_alignment, :question_desktop_alignment
            humanize_survey_design_changes << Array.wrap(t('update_large_fields', { field: field_name }))
          end
        end
      end
    end
  end
end
