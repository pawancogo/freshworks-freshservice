# frozen_string_literal: true
class Itil::ProblemTaskFieldsController < Task::ApplicationController
  include Task::ItTaskFieldsConcern

  private

  # Overridden
  def parent_module
    :problem
  end

  def feature_name
    :itil_modules
  end
end
