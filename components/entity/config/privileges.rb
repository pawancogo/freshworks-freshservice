# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do
  view_entities do
    resource :"entity/entity", only: [:index, :show]
    resource :"entity/entity_field", only: [:index]
    resource :"entity/entity_view", only: [:headers]
  end

  manage_entities do
    resource :"entity/entity", only: [:create, :update, :destroy]
    resource :"entity/entity_field"
  end
end
