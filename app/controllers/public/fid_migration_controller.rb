# frozen_string_literal: true

class Public::FidMigrationController < ApplicationController
  layout false
  skip_before_action :check_privilege
  def config_success
    @main_portal = params['main_portal']
    @portal_id = params['portal_id']
  end
end
