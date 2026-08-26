module Freshid::UserConcernExtensions
  # frozen_string_literal: true
  module ClassMethods
    ###### Overridden ######
    def freshid_lang_timezone_field_update_required?
      true
    end
  end
end
