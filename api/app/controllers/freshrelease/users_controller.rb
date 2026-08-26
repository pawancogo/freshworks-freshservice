# frozen_string_literal: true

module Freshrelease
  class UsersController < ApiApplicationController
    include Freshrelease::BaseControllerMethods
    skip_before_action :load_object

    def modules
      @response_data = allowed_modules
      render '/response'
    end

    private

    def allowed_modules
      {
        tickets: current_user.privilege?(:manage_tickets),
        problems: current_user.privilege?(:view_problems),
        changes: current_user.privilege?(:view_changes),
        assets: current_user.privilege?(:view_ci)
      }
    end
  end
end
