# frozen_string_literal: true

module Freshrelease::BaseControllerMethods
  extend ActiveSupport::Concern

  included do
    before_action :verify_pm_access, :load_app
  end

  private

  def load_app
    @installed_app = current_account.fr_app
    return if @installed_app.present?
    @response_data = { status: 404, body: 'Freshrelease not installed' }
    render '/response', status: :not_found
  end

  def verify_pm_access
    access_denied unless current_user.privilege?(:view_projects)
  end
end
