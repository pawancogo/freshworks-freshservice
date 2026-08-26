# frozen_string_literal: true

module UserFeedback
  class FreddyFeedbackController < ApplicationController
    include Helpers::FreddyFeedbackHelper
    before_action :valid?, only: :create

    # POST /_/freddy_feedback
    def create
      response = post_feedback_data_to_central
      render_data(response)
    end

    private

    def post_feedback_data_to_central
      UserFeedback::PostFeedbackService.new(params[:freddy_feedback]).call
    end

    def render_data(response)
      render json: response, status: :created
    end
  end
end
