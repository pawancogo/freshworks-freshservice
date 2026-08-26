# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class Journey::TasksController < Task::ApplicationController
  include JourneyTasksConcern
  skip_before_action :before_build_object, :build_object, only: [:create]
  skip_before_action :load_object, only: [:show, :update, :form]

  private

  def render_success(data)
    render_data(data)
  end

  def render_error(error_msgs = [], status = :bad_request)
    render_data({ error: error_msgs }, status: status)
  end

  def allowed_to_access?
    true
  end
end
