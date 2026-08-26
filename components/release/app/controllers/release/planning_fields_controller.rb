# frozen_string_literal: true
module Release
  class PlanningFieldsController < Release::ApplicationController
    include Itil::ApiPlanningFieldsConcern
  end
end
