# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  helpdesk_actions do
    resource :"time_off/request", only: [:index, :show, :create, :update, :destroy]
  end

end
