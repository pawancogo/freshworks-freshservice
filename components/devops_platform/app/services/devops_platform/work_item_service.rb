# frozen_string_literal: true
module DevopsPlatform
  class WorkItemService < ApplicationService
    include Constants
    attr_reader :workitem_args, :workitem_assoc_action, :change_id

    def initialize(action, change_id, args)
      @workitem_args = args
      @workitem_assoc_action = action
      @change_id = change_id
    end

    def call
      ACTION_CLASS_BY_NAME[workitem_assoc_action].call(work_item_payload)
    end

    private

    def work_item_payload
      case workitem_assoc_action
      when :associate
        associate_work_item_payload
      when :disassociate
        disassociate_work_item_payload
      else
        {
          action: workitem_assoc_action,
          type: workitem_args[:entity_type],
          entity_id: change_id.to_i,
          page: workitem_args[:page],
          per_page: workitem_args[:per_page]
        }
      end
    end

    def associate_work_item_payload
      {
        application_type: workitem_args[:application_type],
        connection_id: workitem_args[:connection_id].to_i,
        associate_urls: workitem_args[:work_item_urls],
        associate_entity_type: workitem_args[:entity_type],
        entity_id: change_id,
        application_config: construct_application_config
      }
    end

    def disassociate_work_item_payload
      {
        disassociate_entity_type: workitem_args[:entity_type],
        disassociate_ids: workitem_args[:disassociate_ids],
        entity_id: change_id,
        entity: workitem_args[:entity]
      }
    end

    def construct_application_config
      application_config = {}
      APP_APPLICATION_CONFIG[workitem_args[:application_type].to_sym].each do |key|
        application_config[key] = workitem_args[:application_config][key]
      end
      application_config
    end
  end
end
