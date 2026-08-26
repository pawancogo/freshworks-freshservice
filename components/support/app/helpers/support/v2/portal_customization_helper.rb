# frozen_string_literal: true

module Support::V2::PortalCustomizationHelper
  def head
    portal_customization.head.html_safe
  end

  def layout_and_pages
    sanitize_json(
      layout: portal_customization.layout,
      pages: portal_customization.customized_pages,
      translations: portal_customization.translations
    )
  end

  private

  def portal_customization
    @_portal_customization ||= Support::PortalCustomization.new(
      params: params,
      portal: current_portal
    ).call
  end
end
