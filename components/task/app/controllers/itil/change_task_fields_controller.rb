# frozen_string_literal: true
class Itil::ChangeTaskFieldsController < Task::ApplicationController
  include Task::ItTaskFieldsConcern

  private

  # Overridden
  def parent_module
    :change
  end

  def feature_name
    :itil_modules
  end
end
