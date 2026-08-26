# frozen_string_literal: true

module TimeTracking
  module Transformers
    module TimeEntry
      class PrivateShowTransformer < ApplicationService
        include TimeTracking::Constants::TimeEntry
        include Channel::TimeTracking::AssociationsConstants

        attr_accessor :response, :options

        def initialize(response = nil, options = {})
          @response = response
          @options = options
        end

        def call
          transform
        end

        private

        def transform
          load_objects
          if got_tt_resp?
            cleanup_objects
            append_associations
          end
          frame_response
        end

        def load_objects
          @time_entry = response[:time_entry] || {}
        end

        def got_tt_resp?
          @time_entry.present?
        end

        def cleanup_objects(time_entry = @time_entry)
          time_spent_value = time_entry[:time_spent]
          time_spent_value = format_seconds_to_hhmm(time_spent_value) unless private_api?

          time_entry_hash = {
            id: time_entry[:id],
            created_at: time_entry[:created_at],
            updated_at: time_entry[:updated_at],
            timer_running: time_entry[:timer_running],
            billable: time_entry[:billable],
            time_spent: time_spent_value,
            start_time: time_entry[:start_time],
            executed_at: time_entry[:executed_at],
            task_id: time_entry[:workable_id], # Task display_id
            workspace_id: time_entry[:workspace_id],
            note: time_entry[:note],
            agent_id: time_entry[:user_id],
            custom_fields: time_entry[:custom_fields]
          }

          @time_entry = time_entry_hash
          return @time_entry if WorkspaceStrategies::Helpers::TimeTracking.fetch('mode', :itsm)

          msp_fields = {
            end_time: time_entry[:end_time],
            work_type: time_entry[:work_type],
            status: time_entry[:status],
            ts_approval_id: time_entry[:ts_approval_id]
          }
          msp_fields[:ts_approval] = time_entry[:ts_approval] if time_entry[:ts_approval]
          msp_fields[:approval] = time_entry[:approval] if time_entry[:approval]
          @time_entry.merge!(msp_fields)
        end

        def append_associations
          return append_task unless mobile_view?

          append_workspace_details
          append_parent_workable_details
          @time_entry = mobile_view_response
        end

        def append_task(time_entry = @time_entry, add_association = true)
          task = Itil::ItTask.find_by(display_id: time_entry[:task_id]) if time_entry[:task_id].present?

          time_entry[:task] = {
            id: task.display_id,
            human_display_id: task.human_display_id,
            title: task.title,
            owner_id: task.owner_id
          } if task.present? && add_association

          time_entry[:task_id] = nil if task.blank?
          time_entry[:it_task_id] = task&.id
          @time_entry = time_entry
        end

        def frame_response
          {
            "#{options[:root]}": @time_entry
          }
        end

        def format_seconds_to_hhmm(seconds)
          seconds = 0 if seconds.nil? || seconds.blank?
          hours, minutes = seconds.divmod(60).first.divmod(60)
          format('%02d:%02d', hours, minutes)
        end

        def mobile_view?
          options[:mobile_view]
        end

        def append_workspace_details
          lego_response = response[:time_entry]
          return if lego_response[:workspace_id].blank?

          workspace = Account.current.workspaces_from_cache_by_display_ids[lego_response[:workspace_id]]
          return unless workspace

          workspace_hash = WorkspaceBlueprint.render_as_hash(workspace, view: :autocomplete)
          @time_entry[:workspace] = workspace_hash.slice(:id, :name, :logo_url)
        end

        def append_parent_workable_details
          lego_response = response[:time_entry]
          return if lego_response[:parent_workable_id].blank?

          parent_workable_type = lego_response[:parent_workable_type]
          parent_workable_class = parent_workable_type.constantize rescue nil
          return unless parent_workable_class

          parent = parent_workable_class.find_by(display_id: lego_response[:parent_workable_id])
          return unless parent

          model_name = extract_model_name(parent_workable_type)

          @time_entry[:parent_workable] = {
            display_id: parent.display_id.to_s,
            human_display_id: parent.human_display_id,
            model: model_name
          }
        end

        def extract_model_name(parent_workable_type)
          mapped_value = PARENT_MAPPING[parent_workable_type] || PARENT_MAPPING[parent_workable_type.pluralize]
          return mapped_value.gsub(/^itil_/, '').singularize if mapped_value

          parent_workable_type.demodulize.underscore
        end

        def mobile_view_response
          {
            id: @time_entry[:id],
            executed_at: @time_entry[:executed_at],
            workspace: @time_entry[:workspace],
            parent_workable: @time_entry[:parent_workable]
          }
        end
      end
    end
  end
end
