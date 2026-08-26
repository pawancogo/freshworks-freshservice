# frozen_string_literal: true

# rubocop:disable Style/ClassAndModuleChildren
class Portal::LoginConfigBlueprint < ApplicationBlueprint
  view :private_api do
    field :login_type, name: :type
    field :login_configs, name: :configs
    transform ::Portal::LoginConfigTransformer
  end
end
# rubocop:enable Style/ClassAndModuleChildren
