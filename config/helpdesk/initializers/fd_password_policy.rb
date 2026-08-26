require File.dirname(__FILE__) + "/fd_password_policy/acts_as_authentic/password_format"
require File.dirname(__FILE__) + "/fd_password_policy/acts_as_authentic/periodic_logged_in_status"
require File.dirname(__FILE__) + "/fd_password_policy/acts_as_authentic/password_expiry_status"

require File.dirname(__FILE__) + "/fd_password_policy/session/periodic_login_timeout"
require File.dirname(__FILE__) + "/fd_password_policy/session/password_expiry_timeout"

require File.dirname(__FILE__) + "/fd_password_policy/constants"
require File.dirname(__FILE__) + "/fd_password_policy/regex"

#Password format, history and contains username
ActiveRecord::Base.send(:include, FDPasswordPolicy::ActsAsAuthentic::PasswordFormat)
#Periodic login
ActiveRecord::Base.send(:include, FDPasswordPolicy::ActsAsAuthentic::PeriodicLoggedInStatus)
Authlogic::Session::Base.send(:include, FDPasswordPolicy::Session::PeriodicLoginTimeout)
#Password expiry
ActiveRecord::Base.send(:include, FDPasswordPolicy::ActsAsAuthentic::PasswordExpiryStatus)
Authlogic::Session::Base.send(:include, FDPasswordPolicy::Session::PasswordExpiryTimeout)