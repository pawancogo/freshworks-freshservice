module DefaultLocaleConcern
  extend ActiveSupport::Concern
  include Helpdesk::Utils::LocaleMethods
  
  included do
    before_action :set_locale
  end
end
