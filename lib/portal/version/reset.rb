# frozen_string_literal: true

class Portal::Version::Reset
  def initialize(portal:, params: {})
    @portal = portal
    @account = Account.current
    @params = params
  end
  def call
    success = true
    case @params[:to]
    when 'last_published'
      draft_version.reset_pages(params: @params)
    when 'default'
      Portal::Version.reset_all_to_default(@portal)
    when 'try_it_out_initial_version'
      return unless @portal.try_it_out?
      Portal::Version::Migration.new(portal: @portal).call
    else
      success = false
    end
    return success
  end

  private

  def draft_version
    @portal.versions.new.draft
  end
end
