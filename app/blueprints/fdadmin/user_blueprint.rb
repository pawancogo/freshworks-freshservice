# frozen_string_literal: true

class Fdadmin::UserBlueprint < ApplicationBlueprint
  MKP_ADMIN_ROLES = ['Account Admin', 'Admin', 'Administrator', 'Account Administrator', 'Owner']
  view :user_info do
    fields :name, :email, :avatar_url, :account_id
    field :id, name: :user_id
    field :single_access_token, name: :api_key
    field :language, name: :locale
    field :roles do |user|
      roles = user.roles.map(&:name)
      roles -= MKP_ADMIN_ROLES
      roles |= ['Admin'] if user.privilege?(:admin_tasks)
      roles
    end
    field :workspaces do |user|
      user.allowed_workspaces.map do |workspace|
        {
          id: workspace.display_id,
          name: workspace.name
        }
      end
    end
  end
  view :mkp_meta_info do
    field :id, name: :user_id
    field :account_id, name: :account_id
    field :domain_name do |_user , options|
      options[:domain_name]
    end
  end
end
