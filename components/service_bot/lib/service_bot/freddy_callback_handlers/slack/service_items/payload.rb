# frozen_string_literal: true

module ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::Payload
  include ServiceBot::FreddyCallbackHandlers::Slack::Common
  SUGGESTION_COUNT = 3

  private

  def template_params(scope)
    {
      items: items_to_display,
      action_id: "FS_SERVICE_BOT_PLACE_SERVICE_REQUEST_IN_#{scope}",
    }.merge(template_common_values(scope, feedback_property: 'catalog_items'))
  end

  def items_to_display
    Catalog::ItemBlueprint.render_as_hash(suggested_items, view: :va_slack_suggested_items_view)
  end

  def suggested_items
    @items.first(SUGGESTION_COUNT)
  end
end
