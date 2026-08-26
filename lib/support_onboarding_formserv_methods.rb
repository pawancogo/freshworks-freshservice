module SupportOnboardingFormservMethods
  def field_meta(item)
    field = {}
    field[:id] = item[:id]
    field[:type] = item[:type]
    field[:name] = item[:name]
    field[:label] = item[:label]
    field[:field_options] = {}
    if item[:type].eql?(ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph])
      field[:field_options][:rows] = 5
    elsif item[:type].eql?(ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time])
      field[:field_options][:date_only] = "true" if item[:options] == "date_only"
    elsif dropdown_fields.include?(item[:type])
      if item[:options] == "dependent"
        sub_categories = item[:options_meta]
        if sub_categories[0].present?
          level1 = field
          level1[:field_options][:dependent] = "true"
          level1[:choices] = []
          level1[:choices] << {id: item[:id] , value: item[:value], dependent_ids: {}}
          level1[:choices][0][:dependent_ids][:choice] = []
          level1[:choices][0][:dependent_ids][:choice] << sub_categories[0][:id]
          level1[:fields] = []
          level1[:fields] << {id: sub_categories[0][:id], name: sub_categories[0][:name], label: sub_categories[0][:label], type: sub_categories[0][:type], field_options: {dependent: "true"}, choices: []}
          level2 = level1[:fields][0]
          level2[:choices] << {id: sub_categories[0][:id] , value: sub_categories[0][:value], dependent_ids: {}}
          if sub_categories[1].present?
            level2[:choices][0][:dependent_ids][:choice] = []
            level2[:choices][0][:dependent_ids][:choice] << sub_categories[1][:id]
            field[:fields][0][:fields] = []
            field[:fields][0][:fields] << {id: sub_categories[1][:id], name: sub_categories[1][:name], label: sub_categories[1][:label], type: sub_categories[1][:type], field_options: {}, choices: []}

            level3 = field[:fields][0][:fields][0]
            level3[:choices] << {id: sub_categories[1][:id] , value: sub_categories[1][:value]}
          end
        end
      else
        field[:choices] = dropdown_field_choices(item)
      end
    end
    field
  end

  def dropdown_fields
    [ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown]]
  end

  def dropdown_field_choices(item)
    if item[:type] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown]
      [{id: item[:id], value: item[:value]}]
    else
      get_multiselect_choices(item)
    end
  end

  def get_multiselect_choices(item, value = {})
    values_list = []
    return values_list if item[:value].blank?
    field_values = @multiselect_field_values[item[:name]]
    item[:value].each do |val|
      value = field_values&.detect do |c|
        c.symbolize_keys!
        c[:id] == val
      end
      values_list << { id: value[:id], value: sanitize_input(CGI.unescapeHTML(value[:value])) } if value.present?
    end
    values_list
  end

  def sanitize_input(value)
    value.is_a?(String) ? RailsFullSanitizer.sanitize(Helpdesk::HtmlSanitizer.clean(value).try(:gsub, '&amp;', '&')) : value
  end

  def construct_dynamic_meta(item)
      dynamic_sections = item[:options_meta]
      field = field_meta(item)
      field[:field_options][:isSection] = "true"
      field[:field_options][:section_info] = [{sectionFields: [], sectionChoices: []}]
      field[:choices] = [{id: item[:choiceId] , value: item[:value], dependent_ids: {}}]
      field[:choices][0][:dependent_ids][:field] = []
      item[:options_meta].each do |opt|
        field[:field_options][:section_info][0][:sectionFields] << opt[:id]
        field[:choices][0][:dependent_ids][:field] << opt[:id]
      end
      field[:field_options][:section_info][0][:sectionChoices] << item[:value]
      field[:field_options][:section_info] = field[:field_options][:section_info].to_json
      field[:fields] = []
      dynamic_sections.each do |section|
        if Catalog::ItemFormField.lookup_field_check(section[:type])
          field[:fields] << section
        else
          field[:fields] << field_meta(section)
        end
      end
      field
  end

  class CustomAutoCompleteHandler
    class << self
      def query_id(field_name:, field_value:)
         attribute = (field_name == "reporting_manager".freeze) ? :email : :name
         method("get_#{field_name}_id_by_#{attribute}").call("#{attribute}": field_value)
      end

      def get_reporting_manager_id_by_email(email:)
        Account.current.get_user_for_email(email)&.id
      end

      def get_department_name_id_by_name(name:)
        Account.current.departments.find_by(name: name)&.id
      end

      def get_reporting_manager_by_id(id:)
        Account.current.users.find_by(id: id.to_i).try(:name)
      end

      def get_department_name_by_id(id:)
        Account.current.departments.find_by(id: id.to_i).try(:name)
      end
    end
  end

  module EobDateTime
      def date_only?(option)
        option.eql?('date_only')
      end

      def parse_date_time(value)
        DateTime.parse(value)
      end

      def get_date_time_value(option, value)
        date_only?(option) ? [parse_date_time(value), :short_account_date] : [parse_date_time(value).in_time_zone(Time.zone), :short_account_date_with_time]
      end

      def format_date_time(date_time, options = {})
        formated_date(date_time, default_time_hash.merge(options))
      end

      def get_formated_date_time_value(option, value, translate = true)
        date_time, date_type = get_date_time_value(option, value)
        format_date_time(date_time, {format: date_type, translate: translate})
      end

      def default_time_hash
        {format: :short_account_date,  include_year: true, translate: true}
      end

      def self.included(base_class)
        base_class.extend(EobDateTime)
      end
  end

  class CustomDateTimeHandler
   include DateTimeFormatter
   include EobDateTime
    class << self
      def without_translation(option:, value:)
        date = get_formated_date_time_value(option, value, false)
        time = get_date_time_value(option, value)
        [date.split[0], time[0].strftime('%T')]
      end

      def with_translation(option:, value:)
        get_formated_date_time_value(option, value)
      end

      def formatted_date_time(date_time)
        format_date_time(date_time)
      end
    end
  end
end
