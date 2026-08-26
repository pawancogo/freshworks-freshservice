# frozen_string_literal: true
module Seeds
  module Account
    module Itsm
      class ContactFields < Seeds::BaseFixture
        include Seeds::Helper::ContactFields

        def contact_fields_data
          default_contact_fields
        end
      end
    end
  end
end
