# frozen_string_literal: true
module InstanceManagement
  module Modules
    class WorkScheduleConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::BaseConditionConfigurationConcern

      def scoper
        current_account.work_schedules
      end

      def export(model)
        WorkScheduleBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(work_schedule, api_name, model_hash, import_options = {})
        work_schedule ||= scoper.new({api_name: api_name})
        model_hash[:business_calendar_id] = resolve(:BusinessCalendarConfiguration, model_hash.delete(:business_calendar), {workspace_api_name: model_hash.delete(:workspace_api_name)})
        member_api_names = model_hash.delete(:members)
        work_schedule.assign_attributes(model_hash)
        work_schedule.save!
        import_agents(work_schedule, member_api_names)
        import_result(:completed, work_schedule)
      end

      private

      def import_agents(work_schedule, member_api_names)
        incoming_user_ids = (member_api_names || []).filter_map { |api_name|  resolve(:UserConfiguration, api_name, {save_partially_completed: true}) }.compact
        existing_users = work_schedule.users.ids
        add_users = incoming_user_ids - existing_users
        remove_users = existing_users - incoming_user_ids
        update_user_work_schedule_id(add_users, work_schedule.id)
        update_user_work_schedule_id(remove_users)
      end

      def update_user_work_schedule_id(user_ids, work_schedule_id = nil)
        ServiceObjects::User::AssignWorkSchedule.new(account: current_account, work_schedule_id: work_schedule_id, agent_user_ids: user_ids).seed_data
      end

      def current_account
        Account.current
      end

      def construct_hyperlink(model)
        "/a/admin/work-schedules/#{model.id}/edit"
      end

      def fallback_url(_workspace_id)
        '/a/admin/work-schedules'
      end
    end
  end
end
