# frozen_string_literal: true

class WhitelistedIpBlueprint < ApplicationBlueprint
  view :private_api do
    field :enabled
    field :applies_only_to_agents
    field :ip_ranges
  end
end
