# frozen_string_literal: true

module Support
  module V2
    module Journey
      # GET /support/v2/employee_journeys/tasks/:task_id/catalog_items/:id
      # Same payload as Support::V2::Catalog::ItemsController#show but resolves the catalog item
      # without +from_portal_workspaces+ after the same journey task gate as +tasks#form+ / +tasks#show+.
      class TaskCatalogItemsController < Support::V2::Catalog::ItemsController
        include Support::V2::Journey::TaskCatalogItemServiceFormHelper

        before_action :ensure_journey_task_context!, only: [:show]

        private

        JOURNEY_MODULE = 'Journey'.freeze

        def ensure_journey_task_context!
          return render_journey_task_context_error('task_id is required', :bad_request) if params[:task_id].blank?
          return render_journey_task_context_error('Feature not enabled', :forbidden) unless Account.current.features_included?(:journeys)

          @task = find_journey_task_for_catalog_show
          return render_journey_task_context_error('Task not found', :not_found) if @task.blank?

          Task::Service::JourneyTaskableLoader.call(@task)
          load_journey_task_service_form_choices!

          return if catalog_item_id_allowed_by_journey_task_form?(params[:id], @journey_task_service_form_choice_ids)

          render_journey_task_context_error('Catalog item not found', :not_found)
        end

        def find_journey_task_for_catalog_show
          condition = { display_id: params[:task_id].to_i }
          condition[:owner_id] = journey_context_user.id if journey_task_user_scoped_like_form?
          Account.current.itil_tasks.by_module(JOURNEY_MODULE).where(condition).first
        end

        def journey_task_user_scoped_like_form?
          u = journey_context_user
          u.present? && !u.privilege?(:view_journey_requests)
        end

        def journey_context_user
          User.current.presence || current_user
        end

        def render_journey_task_context_error(message, status)
          render json: { error: message }, status: status
        end

        def scoper
          user = journey_context_user
          force_visibility_for_admin = WorkspaceStrategies::Helpers::ServiceCatalog.fetch('force_visibility_for_admin_in_support?')
          items_scope = current_account.catalog_items.active.visible.visible_to_user(user, nil, force_visibility_for_admin)
          items_scope.accessible_to_client(construct_applicable_to_workspace_id(user.tagged_workspace_id))
        end
      end
    end
  end
end
