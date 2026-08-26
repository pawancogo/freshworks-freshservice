# frozen_string_literal: true

module ServiceBot::ExperienceHandler::Slack::ServiceRequest::ModalObjectsHelper
  def item
    @_item ||= Account.current.catalog_items.exclude_archived_ws.active.visible.visible_to_user(User.current).find_by(display_id: service_display_id)
  end

  def complex_form?
    item.va_complex_form?(channel: :slack, workspace_id: @params.dig(:client, :channel_unique_id))
  end

  def item_fields
    @_item_fields ||= item.servicebot_fields
  end

  def item_fields_name
    @_fields_by_name ||= item_fields.map { |field| [field.name.to_sym, field.api_name] }.to_h
  end

  def handle_error_keys(errors)
    errors.to_hash.transform_keys { |error| item_fields_name[error] || error }
  end
end
