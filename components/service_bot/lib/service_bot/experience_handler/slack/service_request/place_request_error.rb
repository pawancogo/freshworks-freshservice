# frozen_string_literal: true

module ServiceBot::ExperienceHandler::Slack::ServiceRequest::PlaceRequestError
  def base_error
    base_err = BaseError.new(:internal_error)
    @errors = log_error_response(base_err).with_indifferent_access
  end

  def render_errors(errors, meta = {})
    return if errors.blank?
    return base_error if !!errors == errors
    req_error = ErrorHelper.format_error(errors, meta)
    @errors = log_error_response(req_error) if req_error.any?
  end

  def log_error_response(errors)
    errors.is_a?(Array) ? errors.map(&:instance_values) : errors.instance_values
  end

  def item_not_found_view
    {
      'type': 'VIEW_UPDATE',
      'view': SlackBlockKitBuilder.new(params: item_not_found_view_data, template: :simple_message_modal).render
    }
  end

  def item_not_found_view_data
    {
      title: I18n.t('answer_bot.slack.requested_items'),
      message: I18n.t('answer_bot.templates.item_not_found')
    }
  end
end
