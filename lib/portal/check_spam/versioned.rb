# frozen_string_literal: true

class Portal::CheckSpam::Versioned
  def initialize(params: )
    @params = params
    @portal_pages = @params[:content][:pages]
    @portal_template = @params[:content][:template]
  end

  def content
    @portal_pages.merge(template).values.compact
  end

  def footer
    @portal_template.slice(:footer)
  end

  private

  def template
    @portal_template.slice(:head, :header, :layout)
  end
end
