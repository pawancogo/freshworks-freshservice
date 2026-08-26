class Integrations::AppBusinessRule < ApplicationRecord 
  self.primary_key = :id
  belongs_to :va_rule, :class_name => 'VaRule', :dependent => :delete
  belongs_to :application, :class_name => 'Integrations::Application'
  belongs_to :installed_application, :class_name => 'Integrations::InstalledApplication'
  belongs_to_account
end
