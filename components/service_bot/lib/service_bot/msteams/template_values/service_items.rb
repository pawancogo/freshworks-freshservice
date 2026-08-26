# frozen_string_literal: true
class ServiceBot::Msteams::TemplateValues::ServiceItems
  include ServiceBot::Helpers::TranslationsHelper
  include ServiceBot::FreddyCallbackHandlers::Msteams::FeedbackMetaData
  SUGGESTION_COUNT = 3
  TRANSLATION_TEXT = %i(few_service_items_related_to_query search_solution_article raise_a_ticket place_request above_doesnt_help_you_can_try search_for_solution_article more_service_items show_more_service_items search_on_portal)

  def initialize(params:)
    @params = params[:params]
    @result_items = params[:result_items]
    @scope = params[:scope]
  end

  def call
    values
  end

  private

  def values
    Catalog::ItemBlueprint.render_as_hash(items_to_display, view: :channel_view, root: :service_items)
                        .merge(feedback_meta: feedback(@scope, feedback_property: 'catalog_items'))
                        .merge(translations(TRANSLATION_TEXT, { query_text: @params[:query_text] }))
                        .merge(template_values)
  end

  def items_to_display
    @result_items.first(SUGGESTION_COUNT)
  end

  def template_values
    ServiceBot::TemplateValues::ServiceItems.new(params: template_params).call
  end

  def template_params
    {
      params: @params,
      result_items: @result_items
    }
  end
end
