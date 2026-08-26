# frozen_string_literal: true

module Itil
  module TaskBusinessRulesConcern
    extend ActiveSupport::Concern

    SUPPORTED_PARENT_CLASSES = %w[Itil::Change Itil::Problem Helpdesk::Ticket].freeze

    included do
      include BusinessRules::ExecControllerMethods
      include BusinessRules::ModelHelper
      include Itil::TaskParentBrConcern
      include Itil::TaskFormBrConcern
    end

    def task_business_rules_enabled?
      Account.current.itsm_task_business_rule?
    end

    private

    def remove_br_failed_tasks
      return unless @br_failed_tasks&.any?

      @items.reject! { |task| @br_failed_tasks.key?(task.display_id) }
    end

    def private_api_request?
      return true if params[:version] == 'private'
      return private_api? if respond_to?(:private_api?)

      false
    end

    def task_br_supported?(task)
      return false if task.blank?
      return false if task.taskable.blank?
      return false if task.taskable.is_a?(Itil::Release)

      SUPPORTED_PARENT_CLASSES.any? { |klass| task.taskable_type == klass }
    end

    def bulk_task_params
      controller_cname = try(:cname) || controller_name.singularize
      return {} if params[controller_cname].blank?
      result = params[controller_cname].to_unsafe_h.except('ids', :ids).symbolize_keys
      result
    end
  end
end
