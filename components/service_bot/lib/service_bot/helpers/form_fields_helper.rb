# frozen_string_literal: true

module ServiceBot::Helpers
  module FormFieldsHelper
    include ServiceBot::Constants

    def check_box_data(field)
      {
          id: field.name,
          type: 'checkbox',
          title: field_label(field),
          error: check_error(field.name),
          value: get_initial_value(field.name, false),
          required: required_field?(field)
      }
    end

    # formserv_form is bool here
    def drop_down_data(field, formserv_form, first_choice_default = false, custom_choices = nil)
      data = {
          id: field.name,
          type: 'dropdown',
          label: field_label(field),
          placeholder: '...',
          error: check_error(field.name),
          required: required_field?(field)
      }
      data[:choices] = (custom_choices || field.choices).map do |choice|
        formserv_form ? {title: choice.value, value: choice.value} : {title: choice[0], value: choice[1].to_s}
      end
      data[:value] = get_initial_value(field.name, first_choice_default ? data[:choices].first[:value] : '')
      data
    end

    # placeholder is bool here
    def text_field_data(field, dom_type, placeholder)
      data = {
          id: field.name,
          type: 'text',
          label: field_label(field),
          isMultiline: [:paragraph, :html_paragraph].include?(dom_type),
          error: check_error(field.name),
          value: get_initial_value(field.name),
          maxLength: [:paragraph, :html_paragraph].include?(dom_type) ? MAX_LENGTH_PARAGRAPH : MAX_LENGTH_STRING,
          required: required_field?(field)
      }
      data[:placeholder] = field.placeholder if placeholder
      data
    end

    # sr_form is bool here
    def date_field_data(field, sr_form)
      data = {
          label: field_label(field),
          type: 'date_time',
          date: {id: "#{field.name}_date", visible: true, value: get_initial_value("#{field.name}_date")},
          time: {id: "#{field.name}_time", visible: true, value: get_initial_value("#{field.name}_time")},
          error: check_error(field.name),
          required: required_field?(field)
      }
      data[:time].merge!({value: '00:00', visible: false}) if sr_form ? field.is_date_only? : field.date_only?
      data
    end

    def check_parent_field_errors(root_field_names)
      parent_field_errors = {}
      root_field_names.each do |field_name|
        parent_field_errors[field_name] = check_error(field_name)
      end
      parent_field_errors
    end

    def get_parent_field_values(root_field_names)
      values = {}
      root_field_names.each do |field_name|
        values[field_name] = get_initial_value(field_name, field_default_value(field_name))
      end
      values
    end

    private

    def check_error(field_name)
      @errors.present? && @errors[field_name].present? && @errors[field_name].join(',')
    end

    def get_initial_value(field_name, default_value = '')
      partial_form_fill_values[field_name].presence || @params['teamsPayload'][field_name].presence || default_value
    end

    def partial_form_fill_values
      @_partial_form_fill_values ||= JSON.parse(@params.dig('teamsPayload', 'field_value_map') || '{}')
    end

    def required_field?(field)
      field.is_a?(Helpdesk::TicketField) ? helpdesk_ticket_required_field?(field) : field.required
    end

    def helpdesk_ticket_required_field?(field)
      User.current.customer? ? field.required_in_portal : field.required
    end
  end
end
