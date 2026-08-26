# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  # Add Privileges here
  edit_service_catalog do
    resource :"multi_lingual/manage_translation"
  end

end
