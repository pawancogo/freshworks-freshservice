module PublicUrlControllerHelper

  def self.included(base)
    base.before_action :check_url_restriction
  end
  # Redirected to login if user not logged in and public url is restricted.
  def check_url_restriction
    access_denied if !current_user && current_account.public_url_restricted?
  end

end