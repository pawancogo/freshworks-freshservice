# frozen_string_literal: true
require 'pagy'
module ServiceBot::ExperienceHandler::Slack::HomeTab::Paginate
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper
  include Pagy::Backend

  DEFAULT_PAGINATE_OPTIONS = {
    per_page: 8,
    page: 1
  }

  def paginate_items(items)
    pagy_countless(items, items: per_page, page: page)
  end

  def page
    (preserved_context['page'] || DEFAULT_PAGINATE_OPTIONS[:page]).to_i
  end

  def per_page
    DEFAULT_PAGINATE_OPTIONS[:per_page].to_i
  end
end
