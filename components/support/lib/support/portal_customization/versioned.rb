# frozen_string_literal: true

class Support::PortalCustomization::Versioned
  def initialize(params:, portal:)
    @portal = portal
    @params = params
  end

  delegate :head, :translations, :preferences, to: :current_version
  def layout
    current_version.as_blueprint(view: :layout).compact
  end

  def customized_pages
    Portal::Page::V2_SHORT_FILE_BY_TOKEN.each_with_object({}) do |page, result|
      result[page[1]] = page_content(page[0])
    end.compact
  end

  # This is used by Theme::SupportController
  def theme_scoper
    current_version
  end

  def theme_version
    "#{Portal::APP_CACHE_VERSION}#{current_version.updated_at.to_i}"
  end
  # This is used by Support::ThemeController

  def published_date
    @portal.current_version&.updated_at
  end

  def published_by
    @portal.current_version.try(:published_by)
  end

  def current_version
    @_current_version ||= (previewable_version || @portal.current_version || default_version)
  end

  private

  def preview?
    User.current && User.current.privilege?(:admin_tasks) && (@portal.preview? || designer_page?)
  end

  def designer_page?
    @portal.preview! if @params[:designer]
    @params[:designer]
  end

  def previewable_version
    case
    when preview?
      @portal.versions.new.draft
    when @params[:page_type].eql?('freshdesk')
      default_version
    else
      nil
    end
  end

  def custom_portal_pages
    if Portal::Version.optimized_custom_pages_enabled?
      current_version.content_with_published_fallback[:pages] || {}
    else
      current_version.content_with_fallback[:pages]
    end
  end

  def default_version
    Portal::Version.default_version(@portal)
  end

  def page_content(page_token)
    custom_portal_pages[page_token].presence
  end
end
