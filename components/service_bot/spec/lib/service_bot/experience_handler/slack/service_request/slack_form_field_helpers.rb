# frozen_string_literal: true

module SlackFormFieldHelpers
  def default_slack_form
    slack_form = Hash.new
    slack_form['cf_check_box_1'] = {  "checkboxoption1": slack_field({type: 'checkboxes'}) }
    slack_form['requester_email'] = { 'requester_email_id': slack_field({type: 'plain_text_input', value: 'sample@freshservice.com' }) }
    slack_form['quantity'] = { 'quantity_id': slack_field({type: 'plain_text_input', value: '1' }) }
    slack_form['description'] = { 'description': slack_field({ type: 'plain_text_input', value: Faker::Lorem.characters(number: 10) }) } if Account.current.service_request_description?
    slack_form.with_indifferent_access
  end

  # rubocop:disable Metrics/AbcSize
  def construct_slack_form(fields = [])
    slack_form = default_slack_form.clone
    fields.each do |field|
      slack_form[form_block_id(field)] = construct_action_hash(field)
      slack_form["#{field.name}_time"] = form_time_field(field) unless field.field_options['date_only'] == 'true'
    end
    slack_form.with_indifferent_access
  end
  # rubocop:enable Metrics/AbcSize

  def slack_number_form(field, value)
    slack_form = default_slack_form.clone
    slack_form[form_block_id(field)] = {
      form_action_id(field) => slack_field({type: 'plain_text_input', value: value })
    }
    slack_form.with_indifferent_access
  end

  def construct_action_hash(field)
    {
      form_action_id(field) => (action_fields[field.dom_type.to_sym] || slack_field({type: 'plain_text_input', value: Faker::Name.name }))
    }
  end

  def form_block_id(field)
    (field.dom_type.to_sym == :date) ? "#{field.name}_date" : field.name
  end

  def form_action_id(field)
    (field.dom_type.to_sym == :date) ? "#{field.api_name}_date" : field.api_name
  end

  def action_fields
    {
      dropdown: slack_field({type: 'static_select', selected_option: selected_option('05:00 PM', '05:00 PM') }),
      date: slack_field({type: 'datepicker', selected_date: random_date.to_s }),
      checkbox: slack_field({type: 'checkboxes', selected_options: selected_options('Yes', 'true') }),
      number: slack_field({type: 'plain_text_input', value: random_number }),
      decimal: slack_field({type: 'plain_text_input', value: random_decimal }),
      paragraph: slack_field({type: 'plain_text_input', value: Faker::Lorem.characters(number: 100) }),
      text: slack_field({type: 'plain_text_input', value: Faker::Name.name })
    }
  end

  def form_time_field(field)
    {
      "#{field.api_name}_time": slack_field({type: 'static_select', selected_option: selected_option('05:00 PM', '05:00 PM') })
    }
  end

  def random_number
    Faker::Number.between(from: 1, to: 50000)
  end

  def random_date
    Faker::Date.between(from: Date.today, to: 1.year.from_now)
  end

  def random_decimal
    Faker::Number.decimal(l_digits: 5, r_digits: 2)
  end

  # rubocop:disable Style/StringLiterals, Metrics/MethodLength, Style/WordArray
  def slack_field(options = {})
    {
      "selectedTime": nil,
      "selectedConversation": nil,
      "selectedChannel": nil,
      "selectedOptions": options[:selected_options],
      "selectedUsers": nil,
      "selectedChannels": nil,
      "selectedUser": nil,
      "type": options[:type],
      "selectedDate": options[:selected_date],
      "selectedConversations": nil,
      "selectedOption": options[:selected_option],
      "value": options[:value]
    }
  end

  def selected_options(text, value)
    [
      {
        "text": {
          "emoji": true,
          "text": text,
          "type": 'plain_text'
        },
        "value": value
      }
    ]
  end

  def selected_option(text, value)
    {
      "text": {
        "emoji": true,
        "text": text,
        "type": 'plain_text'
      },
      "value": value
  }
  end
  # rubocop:disable Style/StringLiterals, Metrics/MethodLength, Style/WordArray
end
