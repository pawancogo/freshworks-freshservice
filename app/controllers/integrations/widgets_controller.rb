class Integrations::WidgetsController < ApplicationController
  skip_before_action :check_privilege, :verify_authenticity_token
end
