# frozen_string_literal: true
module Offboarding
  class RequestFiltersController < Offboarding::ApplicationController
    include ::EobConcerns::RequestFilters
    include ListView::RequestFiltersControllerHelper
    around_replica_for(actions: %i[index show])
    before_action :load_request_filters, only: :index
    # Activity Center - To do
    # before_action :check_hidden_filter, only: [:star, :unstar]
    before_action :check_user_permission, only: [:update, :destroy]
    before_action :check_visibility, only: [:show, :star, :unstar]
    before_action :process_update_filter, only: :update

    def mod_name
      'OffboardingRequest'
    end

    def index
      render '/response'
    end

    def create
      if @item.save
        load_response_data
        render '/response'
      else
        render_custom_errors(@item)
      end
    end

    def update
      if @item.save
        load_response_data
        render '/response'
      else
        render_custom_errors(@item)
      end
    end

    def show
      load_response_data
      render '/response'
    end

    def destroy
      @item.destroy
      head :no_content
    end

    def starred_filter_name
      'starred_offboarding_request_filters'
    end
  end
end
