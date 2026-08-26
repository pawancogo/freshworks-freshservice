# frozen_string_literal: true

module TimeTracking
  module Transformers
    module TimeEntry
      class RequestTransformer < ApplicationService
        include TimeTracking::Constants::TimeEntry

        attr_accessor :request_hash, :parent_entity, :action

        def initialize(request_hash = {}, parent_entity = nil, options = {})
          @request_hash = request_hash
          @parent_entity = parent_entity
          @action = options[:action]
        end

        def call
          safe_send(action)
        end

        private

        def create_time_entry
          common_time_entry_payload
        end

        def update_time_entry
          common_time_entry_payload
        end

        def common_time_entry_payload
          req_body = request_hash['time_entry'].deep_symbolize_keys
          req_body.merge!(parent_workable_time_entry_params)
          req_body.merge!(workable_time_entry_params(req_body))
          req_body.merge!(time_spent_in_seconds(req_body)) if req_body[:time_spent].present?
          req_body
        end

        def time_spent_in_seconds(req_body)
          # Convert hh:mm string to seconds. Say 00:02 string to 120 seconds.
          time_split = req_body[:time_spent].to_s.split(':')
          { time_spent: (time_split.first.to_i.hours + time_split.last.to_i.minutes).to_i }
        end

        def parent_workable_time_entry_params
          {
            parent_workable_id: parent_entity.display_id,
            parent_workable_db_id: parent_entity.id,
            parent_workable_type: parent_entity.class.name,
            workspace_id: parent_entity.workspace_id
          }
        end

        def workable_time_entry_params(params = {})
          workable_params = {}
          workable_params[:workable_id] = params[:it_task_id]
          workable_params[:workable_type] = TASK_TYPE if params[:it_task_id].present?
          workable_params
        end
      end
    end
  end
end
