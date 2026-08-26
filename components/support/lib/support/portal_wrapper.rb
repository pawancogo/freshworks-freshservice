# frozen_string_literal: true
class Support::PortalWrapper
  delegate :portal_name, :logo_url, :linkback_url, :contact_info, to: :version

  def initialize(portal:, params: {})
    @portal = portal
    @drop = portal.to_liquid
    @params = params
  end

  def method_missing(method_name, *args, &block)
    @drop.public_send(method_name, *args, &block)
  end

  private

  def version
    (@portal.portal_designer? || @portal.try_it_out? ) ? current_version : @drop
  end

  def current_version
    Support::PortalCustomization::Versioned.new(portal: @portal, params: @params).current_version
  end
end
