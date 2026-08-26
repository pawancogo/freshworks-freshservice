# frozen_string_literal: true
module ServiceBot::ExperienceHandler::Slack::ServiceRequest::ModalParamsHelper
  def slack_form
    @_slack_form ||= @params[:action_block][:payload][:view][:state][:values].to_h.with_indifferent_access
  end

  def requester_email
    @_requester_email ||= @params[:action_block][:payload][:view][:state][:values][:requester_email][:requester_email_id][:value]
  end

  def user_email
    @_user_email ||= @params['app_users'].first['profile']['profile_unique_id']
  end

  def slack_scope
    @params[:action_block][:scope]
  end

  def context_meta_data_dm
    {
      display_id: meta_data_context['display_id'],
      user_email: user_email,
      trace_id: meta_data_context['trace_id'],
      response_url:  response_url,
      conversation_id: meta_data_context['conversation_id']
    }
  end

  def context_meta_data_group
    {
      display_id: meta_data_context['display_id'],
      parent_thread_id: meta_data_context['parent_thread_id'],
      group_id: meta_data_context['group_id'],
      trace_id: meta_data_context['trace_id'],
      response_url:  response_url,
      conversation_id: meta_data_context['conversation_id']
    }
  end

  def response_url
    response_url_from_button || meta_data_context['response_url']
  end

  def response_url_from_button
    @params.dig('action_block', 'payload', 'responseUrl')
  end

  def private_metadata
    group_thread_call? ? context_meta_data_group : context_meta_data_dm
  end

  def group_thread_call?
    meta_data_context['parent_thread_id'].present? || meta_data_context['group_id'].present?
  end

  def meta_data_context
    @_meta_data_context ||= JSON.parse(meta_data_view || meta_data_action)
  end

  def meta_data_view
    @params.dig('action_block', 'payload', 'view', 'privateMetadata')
  end

  def meta_data_action
    @params.dig('action_block', 'payload', 'actions', 0, 'value')
  end

  def service_display_id
    meta_data_context['display_id']
  end

  def service_request_form_params
    @_service_request_form_params ||= handle_form_values
  end

  def handle_form_values
    item_fields.each do |field|
      case field.dom_type
      when 'text'
        text_val = slack_form_params[field.name.to_sym]
        slack_form_params[field.name.to_sym] = text_val[0..251] << '...' if text_val.to_s.size > 255
      when 'date'
        slack_form_params["#{field.name}_time".to_sym] = '00:00:00Z' if handle_default_time(field)
      end
    end
    slack_form_params
  end

  def handle_default_time(field)
    (field.field_options['date_only'] == 'true' ||
      slack_form_params["#{field.name}_time".to_sym].nil?) && slack_form_params["#{field.name}_date".to_sym].present?
  end

  def slack_form_params
    @_slack_form_params ||= slack_form.map { |block_id, block_value| handle_field_values(block_id, block_value) }.to_h
  end

  def handle_field_values(block_id, block_value)
    action_id = block_value.keys.first.to_s
    block_id = extract_block_id(block_id).to_sym
    elem = block_value[action_id]
    case elem[:type].to_sym
    when :static_select
      value = elem[:selectedOption][:value] if elem[:selectedOption].present?
    when :multi_static_select
      value = multi_select_values(elem[:selectedOptions]) if elem[:selectedOptions].present?
    when :checkboxes
      value = elem[:selectedOptions].first[:value] if elem[:selectedOptions].present?
    when :datepicker
      value = elem[:selectedDate]
    else
      value = elem[:value]
    end
    [block_id, value]
  end

  def extract_block_id(block_id)
    JSON.parse(block_id)['block_id']
  rescue
    block_id
  end

  def multi_select_values(elements)
    elements.each_with_object([]) { |field, ms_values| ms_values << field[:value] }
  end
end
