# frozen_string_literal: true

class Support::PortalCustomization::Default
  def initialize(params:, portal:)
    @portal = portal
    @preview = portal.preview?
    @params = params
  end

  def head
    portal_template.head || Portal::Template::DEFAULT_SUPPORT_V2_HEAD
  end

  def layout
    portal_template.as_blueprint(view: :support).compact
  end

  def customized_pages
    @_customized_pages ||= begin
      Portal::Page::V2_SHORT_FILE_BY_TOKEN.each_with_object({}) do |page, result|
        customized_page = @preview ? draft_content(page[0]) : published_content(page[0])
        result[page[1]] = customized_page if customized_page
      end
    end
  end

  # This is used by Support::ThemeController
  def theme_scoper
    portal_template
  end

  def theme_version
    @preview ? "#{Time.now.to_i}&preview=true" : "#{Portal::APP_CACHE_VERSION}#{portal_template.updated_at.to_i}"
  end
  # This is used by Support::ThemeController

  def translations
    nil
  end

  delegate :preferences, to: :portal_template

  def published_date
    Account.current.main_portal_from_cache.template.updated_at
  end

  private

  def portal_template
    @_portal_template ||= begin
      case
      when @params[:page_type].eql?('freshdesk')
        Account.current.portal_templates.new
      when @preview
        @portal.template.get_draft || @portal.template
      else
        @portal.template
      end
    end
  end

  # PAGES - START
  def draft_content(page_name)
    draft_pages[page_name].try(:content)
  end

  def published_content(page_name)
    page_type = Portal::Page.page_key_by_token[page_name]
    published_pages[page_type].try(:content)
  end

  def draft_pages
    @_draft_pages ||= portal_template.pages_from_cache
  end

  def published_pages
    @_published_pages ||= portal_template.pages.index_by do |page|
      page.page_type
    end
  end
end
