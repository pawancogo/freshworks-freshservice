# frozen_string_literal: true
module Asset
  module AssignmentHistories
    extend ActiveSupport::Concern

    included do
      after_commit :assignment_history_on_create, on: :create
      after_commit :assignment_history_on_update, on: :update
    end

    private

    def assignment_history_on_create
      return unless used_by_changed?
      current_user = get_current_user
      create_new_assignment_entry(current_user)
    end

    def assignment_history_on_update
      current_user = get_current_user
      if used_by_changed?
        if model_changes[:user_id][1].present? && model_changes[:user_id][0].nil?
          create_new_assignment_entry(current_user)
        else
          old_assignment = find_active_old_assignment_entry
          update_old_assignment_entry(old_assignment, current_user) if old_assignment.present?
          create_new_assignment_entry(current_user) if model_changes[:user_id][1].present? && old_assignment.present?
        end
      elsif assigned_on_changed?
        handle_update_for_assigned_on
      end
    end

    def create_new_assignment_entry(current_user)
      attributes = {
        user_id: model_changes[:user_id][1]
      }
      attributes[:assigned_on] = model_changes[:assigned_on][1] if assigned_on_changed?
      attributes.merge!(source_details(:assigned_by, current_user))
      create_assignment_entry(attributes)
    rescue => e
      log_error("Error creating new assignment entry for Account ID: #{account_id}, Asset ID: #{id}, User ID: #{attributes[:user_id]} \n#{e.message}\n#{e.backtrace.join("\n")}")
    end

    def create_assignment_entry(attributes)
      ActiveRecord::Base.transaction do
        user_assignment_histories.create!(attributes)
        create_migrated_assignment_activities_entry if @user_assignment_activity&.id.present? && (new_assignment_activity? || reassignment_activity?) # remove this line and transaction block on cleanup of asset_assignment_activities table
      end
    end

    def update_old_assignment_entry(old_assignment, current_user)
      assigned_till = ( assigned_on_changed? && model_changes[:assigned_on][1].present? ) ? model_changes[:assigned_on][1] : Time.current
      begin
        attributes = { assigned_till: assigned_till }
        attributes.merge!(source_details(:unassigned_by, current_user))
        ActiveRecord::Base.transaction do
          old_assignment.update!(attributes)
          create_migrated_assignment_activities_entry if @user_assignment_activity&.id.present? && assigned_to_none_activity? # remove this line and transaction block on cleanup of asset_assignment_activities table
        end
      rescue => e
        log_error("Error updating assignment with id: #{old_assignment.id}, for Account ID: #{account_id}, Asset ID: #{id} \n#{e.message}\n#{e.backtrace.join("\n")}")
      end
    end

    def source_details(assignment_type, current_user)
      source_hash = {}
      source = get_source
      source_hash[assignment_type] = current_user.id if source.value == ::Cmdb::CmdbHelper::USER_AUTHOR
      source_hash[:"#{assignment_type}_source_id"] = source.choice_id
      source_hash
    end

    def get_source
      source_name = RequestStore.store[:discovery_author].presence
      source_name ||= Thread.current[:"va_action_#{id}_#{Account.current.id}"].present? ? ::Cmdb::CmdbHelper::WORKFLOW_AUTHOR : ::Cmdb::CmdbHelper::USER_AUTHOR
      ::Cmdb::ConfigItemSource.find_by(value: source_name)
    end

    def handle_update_for_assigned_on
      old_assignment = user_assignment_histories.where(assigned_till: nil).last
      begin
        old_assignment.update!(assigned_on: model_changes[:assigned_on][1]) if old_assignment.present?
      rescue => e
        log_error("Error updating assigned_on for assignment with id: #{old_assignment.id} \n#{e.message}\n#{e.backtrace.join("\n")}")
      end
    end

    def create_migrated_assignment_activities_entry
      migrated_assignment_activities.create!(assignment_activity_id: @user_assignment_activity.id)
    end

    def get_current_user
      User.current || sys_user
    end

    def assigned_on_changed?
      model_changes.key?(:assigned_on)
    end

    def used_by_changed?
      model_changes.key?(:user_id)
    end

    def find_active_old_assignment_entry
      user_assignment_histories.where(assigned_till: nil, user_id: model_changes[:user_id][0]).last
    end

    def log_error(message)
      Rails.logger.error(message)
    end

    def assigned_to_none_activity?
      @user_assignment_activity.description.eql?('itil.activities.config_item.user.assigned_to_none.long')
    end

    def reassignment_activity?
      @user_assignment_activity.description.eql?('itil.activities.config_item.user.reassigned.long')
    end

    def new_assignment_activity?
      @user_assignment_activity.description.eql?('itil.activities.config_item.user.assigned.long')
    end
  end
end
