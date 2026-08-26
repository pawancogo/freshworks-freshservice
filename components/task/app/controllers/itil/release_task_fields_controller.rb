# frozen_string_literal: true
class Itil::ReleaseTaskFieldsController < Task::ApplicationController
  include Task::ItTaskFieldsConcern

  private

  # Overridden
  def parent_module
    :release
  end

  def feature_name
    :itil_modules
  end
end
