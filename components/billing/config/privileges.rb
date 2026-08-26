# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  # Add Privileges here
  manage_account do
    resource :"trial/subscription", only: [:create, :cancel, :dismiss_banner, :contact_support, :remove_feature]
  end
end
