# frozen_string_literal: true
module Search
  module V2
    class TasksController < ApplicationController
      include Search::SearchResultJson
      include Search::V2::AbstractController
      before_action :parse_workspace_ids, if: -> { params[:workspace_ids].present? }

      private

      def construct_es_params
        super.tap do |es_params|
          fq = Workspace::PermissibleQuery::TaskGlobalSearch.build(current_user, workspace_ids: params[:workspace_ids]).to_s
          es_params[:freshquery] = fq if fq.present?
          es_params[:size]            = @size
          es_params[:sort_by]         = @search_sort
          es_params[:sort_direction]  = @sort_direction
        end
      end

      def parse_workspace_ids
        params[:workspace_ids] = params[:workspace_ids].split(',').map!(&:to_i) unless params[:workspace_ids].is_a?(Array)
      end
    end
  end
end
