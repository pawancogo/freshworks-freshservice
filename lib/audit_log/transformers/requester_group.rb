# frozen_string_literal: true
module AuditLog
  module Transformers
    class RequesterGroup < AuditLog::Transformers::ModuleTransformer
      include TransformerConstants

      def initialize(entry, options = {})
        super
        @filter_hash = get_filter_config_data
        return unless msp_enabled?
        module_key = "js_translations.audit_logs.transformer.object_type.msp_requestergroup"
        @module_name = I18n.exists?(module_key) ? I18n.t(module_key) : @entry[:content][:type]
      end

      def humanize_create(humanized_changes)
        super
        description_change = @entry.dig(:content, :changes, :description)
        if description_change
          attribute_name = attribute_translation('description')
          humanized_changes << Array.wrap( t('set_attribute', {attribute_name: attribute_name, attribute_val: ""}) )
        end
        manual_addition = @entry.dig(:content, :changes, :manual_addition)
        attribute_name = module_level_translation('member_addition_method')
        method = manual_addition ? module_level_translation('manual') : module_level_translation('conditional', {})
        humanized_changes << Array.wrap(t('set_attribute', { attribute_name: attribute_name, attribute_val: method }))
        return if manual_addition
        filter_data_arr = @entry.dig(:content, :changes, :filter_data)
        filter_data = filter_data_arr[1]
        filter_ui_data = []
        filter_ui_data << Array.wrap(t('set_attribute', { attribute_name: module_level_translation('conditions'), attribute_val: '' }))
        filter_ui_data.concat( parse_filter_data(filter_data) )
        humanized_changes << filter_ui_data
      end

      private

      def msp_enabled?
        ::Account.current.msp_enabled?
      end

      def current_account
        ::Account.current
      end

      def parse_filter_data(filter_data)
        match_type = filter_data[:match_type]
        filter_ui_data = []
        filter_ui_data << ["#{module_level_translation('match_type')} : #{match_type}"]
        filters = filter_data[:filters]
        parsed_data_hash = build_parsed_data_hash(filters)
        filter_ui_data.concat(build_filter_ui_data(parsed_data_hash))
        filter_ui_data
      end

      def build_parsed_data_hash(filters)
        parsed_data_hash = {}
        filters.each do |filter|
          filter_name = filter_name_translation(filter[:name])
          filter_name = "#{t('custom_field', {})} #{filter_name}" if filter[:name].start_with?('cf_')
          operator = operator_translation(filter[:operator])
          value = value_translation(filter[:name], filter[:value])
          parsed_data_hash[filter_name] ||= {}
          parsed_data_hash[filter_name][operator] = Array(parsed_data_hash[filter_name][operator]).push(value).flatten
        end
        parsed_data_hash
      end

      def build_filter_ui_data(parsed_data_hash)
        filter_ui_data = []
        parsed_data_hash.each do |filter_name, operator_value_hash|
          operator_value_hash.each do |operator, value|
            if filter_name == filter_name_translation('vip_user')
              filter_ui_data << ["#{module_level_translation(filter_name)} : #{operator}"]
            else
              translated_filter_name = filter_name.start_with?(t('custom_field', {})) ? filter_name : module_level_translation(filter_name)
              filter_ui_data << ["#{translated_filter_name} #{operator} : #{value.join(', ')}"]
            end
          end
        end
        filter_ui_data
      end

      def process_filter_data_change_for_update(humanized_changes, state_change)
        old_filter_data = state_change[0]
        new_filter_data = state_change[1]
        return if old_filter_data.blank? && new_filter_data.dig(:filters).empty?

        old_filter_ui_data = parse_filter_data(old_filter_data).sort
        new_filter_ui_data = parse_filter_data(new_filter_data).sort

        only_new_filters = new_filter_ui_data - old_filter_ui_data
        only_old_filters = old_filter_ui_data - new_filter_ui_data
        return if only_new_filters.empty? && only_old_filters.empty?

        changes_arr = build_changes_array(only_old_filters, only_new_filters)
        humanized_changes << changes_arr
      end

      def build_changes_array(only_old_filters, only_new_filters)
        changes_arr = []
        changes_arr << Array.wrap(t('update_large_fields', { field: module_level_translation('conditions') }))
        changes_arr << build_from_array(only_old_filters)
        changes_arr << build_to_array(only_new_filters)
        changes_arr
      end

      def build_from_array(only_old_filters)
        from_arr = []
        from_arr << Array.wrap("#{t('from')}:")
        if only_old_filters.empty?
          from_arr << [t('none')]
        else
          only_old_filters.each do |filter|
            from_arr << filter
          end
        end
        from_arr
      end

      def build_to_array(only_new_filters)
        to_arr = []
        to_arr << Array.wrap("#{t('to')}:")
        if only_new_filters.empty?
          to_arr << [t('none')]
        else
          only_new_filters.each do |filter|
            to_arr << filter
          end
        end
        to_arr
      end

      def operator_translation(key, **kwargs)
        translation_key = "js_translations.filter_component.operators.#{key}"
        I18n.exists?(translation_key) ? I18n.t(translation_key, **kwargs) : parse_key(key)
      end

      def filter_name_translation(filter_name)
        matching_hash = @filter_hash.find { |hash| hash[:name] == filter_name }
        return matching_hash[:label] if matching_hash
        filter_name
      end

      def get_language_name(language_id)
        language_hash = @filter_hash.find { |hash| hash[:name] == 'language' }
        language_id_name_hash = language_hash[:choices].find { |choice| choice[:id] == language_id.to_sym }
        language_id_name_hash[:name]
      end

      def value_translation(filter_name, value)
        case filter_name
        when 'departments'
          translate_departments(value)
        when 'location'
          translate_location(value)
        when 'language'
          translate_language(value)
        when 'reporting_manager_id'
          translate_reporting_manager_id(value)
        else
          translate_default(value)
        end
      end

      private

      def translate_departments(value)
        return get_department_name(value) unless value.is_a?(Array)
        value.map { |id| get_department_name(id) }.join(', ')
      end

      def translate_location(value)
        [get_location_name(value)].join(', ')
      end

      def translate_language(value)
        return get_language_name(value) unless value.is_a?(Array)
        value.map { |id| get_language_name(id) }.join(', ')
      end

      def translate_reporting_manager_id(value)
        return get_user_name(value) unless value.is_a?(Array)
        value.map { |id| get_user_name(id) }.join(', ')
      end

      def translate_default(value)
        value.is_a?(Array) ? value.join(', ') : value
      end

      def get_filter_config_data
        filter_hash = [
          { name: 'departments', label: (msp_enabled? ? I18n.t('admin.home.index.companies') : I18n.t('admin.home.index.departments')), choices: []},
          { name: 'job_title', label: I18n.t('itil.requester_import.job_title'), choices: [] },
          { name: 'location', label: I18n.t('user.location'), choices: []},
          { name: 'language', label: I18n.t('itil.requester_import.language'), choices: Va::Constants::AVAILABLE_LOCALES.each_with_object([]) { |lan, arr| arr.push(id: lan[0], name: lan[1]) }},
          { name: 'time_zone', label: I18n.t('itil.requester_import.time_zone') },
          { name: 'reporting_manager_id', label: I18n.t('user.reporting_manager'), choices: []},
          { name: 'email_domains', label: I18n.t('user.email_domain'), choices: []},
          {name: 'vip_user', label: I18n.t('itil.requesters.vip_user')}
        ]
        special_case = {'' => I18n.t("none")}
        custom_fields = current_account.contact_form.custom_dropdown_contact_fields
        custom_fields.each do |custom_field|
          choice_hash = custom_field.choices.each_with_object({}) { |obj, hash| hash[obj[:name]] = obj[:name] }
          filter_hash.push({ name: custom_field.name, label: custom_field.label, choices: special_case.merge(choice_hash)})
        end
        # fetching text and phone custom fields
        str_custom_fields = current_account.contact_form.custom_string_contact_fields
        str_custom_fields.each do |custom_field|
          filter_hash.push({ name: custom_field.name, label: custom_field.label, choices: []})
        end
        filter_hash
      end
    end
  end
end
