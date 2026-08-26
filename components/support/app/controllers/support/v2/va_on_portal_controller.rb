# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class Support::V2::VaOnPortalController < Support::V2::BaseController
  def index
    render_response(payload:{})
  end
end
