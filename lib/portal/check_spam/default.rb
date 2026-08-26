# frozen_string_literal: true

class Portal::CheckSpam::Default
  def initialize(params: )
    @params = params
    @portal_page = @params[:portal_page] || {}
    @portal_template = @params[:portal_template] || {}
  end

  def content
    pages.concat(template).compact
  end

  def footer
    @portal_template.slice(:footer)
  end

  private

  def pages
    [ @portal_page.dig(:content) ]
  end

  def template
    @portal_template.slice(:head, :header, :layout).values
  end
end
