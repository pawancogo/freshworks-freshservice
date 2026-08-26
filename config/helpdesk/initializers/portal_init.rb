# frozen_string_literal: true
Rails.application.config.to_prepare do

ActionView::Template.register_template_handler(:portal, Portal::PortalView)

Liquid::Template.register_tag('translate', Portal::Tags::Translate)
Liquid::Template.register_tag('snippet', Portal::Tags::Snippet)
Liquid::Template.register_tag('paginate', Portal::Tags::Paginate)

Liquid::Template.register_filter Liquid::Filters::LiquidI18nRails
end
