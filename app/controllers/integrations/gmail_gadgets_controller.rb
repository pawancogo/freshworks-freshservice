class Integrations::GmailGadgetsController < ApplicationController
  skip_before_action :check_privilege, :verify_authenticity_token
  before_action :allow_iframe_requests
  def spec
  	render "spec", formats: :xml
  end
end
