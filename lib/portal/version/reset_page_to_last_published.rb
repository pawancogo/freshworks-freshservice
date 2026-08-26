# frozen_string_literal: true

class Portal::Version::ResetPageToLastPublished
  PAGE_MAP = {
    'home-page-designer': 'portal_home'
  }.with_indifferent_access

  def initialize(params:, portal:)
    @params = params
    @portal = portal
  end

  def call
    new_content = draft.content.dup
    new_content[:pages] = (new_content[:pages] || {}).except(*pages)
    new_content[:template] = (new_content[:template] || {}).except(*@params[:template])
    @portal.versions.new(content: new_content).draft!
  end

  private

  def draft
    @_draft ||= @portal.versions.new.draft
  end

  def pages
    PAGE_MAP[@params[:pages]] || @params[:pages]
  end
end
