# frozen_string_literal: true

class Portal::Version::Migration::V2
  def initialize(portal:)
    @portal = portal
    @account = Account.current
    @current_user = User.current
  end

  def call
    @portal.versions.new(content: content).draft!
  end

  def content
    { template: template.as_blueprint(view: :portal_designer_migration).compact,
      pages: pages }
  end

  def template
    @template ||= @portal.template
  end

  def pages
    template.pages.each_with_object({}) do |page, output|
      next if Portal::Page.page_token_by_key[page.page_type].eql?(:portal_home)
      output[Portal::Page.page_token_by_key[page.page_type]] = page.content
    end
  end
end
