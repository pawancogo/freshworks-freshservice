# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  # Add Privileges here

  manage_workspace do
    resource :webhook, controller: 'webhooks',
             only: [:all, :create, :show, :index, :destroy] do
    end
  end

  manage_agents do
    resource :webhook, controller: 'webhooks',
             only: [:all, :create, :show, :index, :destroy] do
    end
  end
end
