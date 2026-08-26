# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do
  admin_tasks do
    resource :'instance_management/cloned_instance', only: [:create, :index, :update, :show, :destroy, :update_scheduled_instances]
    resource :'instance_management/config_set'
    resource :'instance_management/instance_configuration'
  end

  manage_account do
    resource :'instance_management/cloned_instance', only: [:create, :index, :update, :show, :destroy, :update_scheduled_instances]
    resource :'instance_management/config_set'
    resource :'instance_management/instance_configuration'
  end

  manage_agents do
    resource :'instance_management/cloned_instance', only: [:index]
    resource :'instance_management/config_set'
    resource :'instance_management/instance_configuration'
  end

  manage_workspace do
    resource :'instance_management/cloned_instance', only: [:index]
    resource :'instance_management/config_set'
    resource :'instance_management/instance_configuration'
  end
end
