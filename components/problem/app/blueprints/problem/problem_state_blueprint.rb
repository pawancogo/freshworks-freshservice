# frozen_string_literal: true
module Problem
  class ProblemStateBlueprint < ApplicationBlueprint
    view :private_api_show do
      field :closed_at
      field :sla_timer_stopped_at, name: :stopped_since
    end
  end
end
