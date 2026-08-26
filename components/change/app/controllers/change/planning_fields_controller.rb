# frozen_string_literal: true
module Change
  class PlanningFieldsController < Change::ApplicationController
    include Itil::ApiPlanningFieldsConcern
  end
end
