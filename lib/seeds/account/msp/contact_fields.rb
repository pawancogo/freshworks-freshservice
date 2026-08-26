# frozen_string_literal: true
module Seeds
  module Account
    module Msp
      class ContactFields < Seeds::BaseFixture
        include Seeds::Helper::ContactFields

        def contact_fields_data
          additional_information_group = UserFieldGroup.find_by(label: NEW_USER_FIELD_GROUP_LABELS[1])
          fields_data = default_contact_fields
          vip_user_index = fields_data.index { |field| field[:name] == 'vip_user' }

          fields_data.insert(vip_user_index + 1, {
            name: 'ticket_workspace_head',
            label: 'Can see all tickets from this client',
            user_field_group_id: additional_information_group.id
          })

          fields_data
        end
      end
    end
  end
end
