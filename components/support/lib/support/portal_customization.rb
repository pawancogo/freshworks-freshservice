# frozen_string_literal: true
class Support::PortalCustomization
  CUSTOMIZATION = {
    versioned: Support::PortalCustomization::Versioned,
    default: Support::PortalCustomization::Default
  }
  def initialize(params:, portal:)
    @portal = portal
    @params = params
  end

  def call
    CUSTOMIZATION[type].new(params: @params, portal: @portal)
  end

  private

  def type
    versioned_portal? ? :versioned : :default
  end

  def versioned_portal?
    designer_page? ? @portal.allow_portal_designer? : @portal.allow_portal_designer_preview?
  end

  def designer_page?
    @params[:designer].present?
  end
end
