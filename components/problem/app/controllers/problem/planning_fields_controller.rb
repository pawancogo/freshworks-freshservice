# frozen_string_literal: true
module Problem
  class PlanningFieldsController < Problem::ApplicationController
    include Itil::ApiPlanningFieldsConcern
  end
end
