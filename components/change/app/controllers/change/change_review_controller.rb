# frozen_string_literal: true
module Change
  class ChangeReviewController < Change::ApplicationController
    include Itil::ApiPlanningFieldsConcern

    def index
      render_data(Hash.new) and return unless @parent.change_review
      render_view(blueprint, @parent.change_review, :ok, { view: blue_print_view_name, root: response_root_key_name })
    end

    private

    def blueprint
      ChangeReviewBlueprint
    end

    def delegator_class
      ReviewDelegator
    end

    def blue_print_view_name
      :private_api
    end

    def response_root_key_name
      :change_review
    end

    def delegator_params
      { review_id: params[:id] } if update? || destroy?
    end

    def validate_planning_type
      params.require(update_required_params) if update?
    end
  end
end
