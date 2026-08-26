# frozen_string_literal: true

module Journeys
  module JourneyPermission
    # Check permission for journey request activities/tasks (view or edit)
    def journey_request_activity_permission?(task, check_edit = false)
      return false if task.blank?
      return true unless task.taskable_type == 'Journey'

      privilege = check_edit ? 'EDIT_JOURNEY_REQUESTS' : 'VIEW_JOURNEY_REQUESTS'
      ::Journeys::ApiHelper.check_task_permission(task, check_edit, privilege)
    end

    # Check permission to view journey request activities/tasks
    def journey_request_activity_view_permission?(task)
      journey_request_activity_permission?(task, false)
    end

    # Check permission to edit journey request activities/tasks
    def journey_request_activity_edit_permission?(task)
      journey_request_activity_permission?(task, true)
    end

    # Check permission to view journey requests
    def journey_request_view_permission?(journey_request_id)
      return false if journey_request_id.blank?

      ::Journeys::ApiHelper.check_journey_request_permission(journey_request_id, check_view_access: true, check_edit_access: false)
    end

    # Check permission to edit journey requests
    def journey_request_edit_permission?(journey_request_id)
      return false if journey_request_id.blank?

      ::Journeys::ApiHelper.check_journey_request_permission(journey_request_id, check_view_access: false, check_edit_access: true)
    end

    def check_journey_task_update_permission(task, current_user, error_handler = nil)
      if task.completed?
        check_completed_task_update_permission(task, current_user, error_handler)
      else
        return true if task.owner == current_user
        check_active_task_update_permission(task, current_user, error_handler)
      end
    end

    def check_journey_task_view_permission(task, current_user, error_handler = nil)
      return true if task.owner == current_user
      return handle_permission_error(:access_denied, 403, error_handler) unless current_user&.privilege?(:view_journey_requests)
      return handle_permission_error(:access_denied, 403, error_handler) unless journey_request_activity_view_permission?(task)

      true
    end

    private

    def check_active_task_update_permission(task, current_user, error_handler)
      return true if task.owner == current_user
      return handle_permission_error(:access_denied, 403, error_handler) unless current_user.privilege?(:edit_journey_requests)
      return handle_permission_error(:access_denied, 403, error_handler) unless journey_request_activity_view_permission?(task)

      true
    end

    def check_completed_task_update_permission(task, current_user, error_handler)
      return handle_permission_error(:access_denied, 403, error_handler) if task.task_type.eql?(TaskForm::PLAIN_TASK) || !current_user&.privilege?(:edit_journey_requests)
      return handle_permission_error(:access_denied, 403, error_handler) unless journey_request_activity_edit_permission?(task)

      true
    end

    def handle_permission_error(error_type, status_code, error_handler)
      if error_handler
        error_handler.call(error_type, status_code)
      else
        false
      end
    end
  end
end
