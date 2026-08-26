# frozen_string_literal: true

class Admin::DkimConfigBlueprint < ApplicationBlueprint
  view :private_index do
    fields :id, :email_domain, :status
  end

  view :private_show do
    include_view :private_index
    fields :dkim_config
  end
end
