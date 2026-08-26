# frozen_string_literal: true

module Central
  class AnalyticsSyncWorker < BaseWorker
    sidekiq_options queue: :central_sync, retry: 0

    ASSOCIATION_MAP = {Ticket: :tickets, Problem: :problems, Change: :itil_changes, Release: :releases}.freeze
    EMAIL_CONFIG_MODEL_NAME = 'EmailConfig'.freeze
    APPROVAL_PARENTS = [:tickets, :itil_changes].freeze
    ANALYTICS_SYNC_META = 'analytics_sync'.freeze

    def perform(args)
      Rails.logger.debug("Processing AnalyticsSyncWorker for acc_id:[#{Account.current.id}]")
      model_name = args[:model_name].to_sym
      sync_child_models(ASSOCIATION_MAP[model_name], args[:id]) if ASSOCIATION_MAP.key?(model_name)
      sync_email_config(args[:id]) if EMAIL_CONFIG_MODEL_NAME.eql?(args[:model_name])
    end

    def sync_email_config(email_config_id)
      email_config = Account.current.email_configs.find_by(id: email_config_id)
      Rails.logger.info "AnalyticsSyncWorker #{Account.current.id}, email_config id: #{email_config_id} not found" and return unless email_config
      central_properties = email_config.collect_properties_v2(construct_sync_properties('email_config'))
      email_config.send(:push_to_central_v2, central_properties)
    end

    def sync_child_models(parent_association, parent_entity_id)
      parent_entity = Account.current.send(parent_association).find_by(id: parent_entity_id)
      Rails.logger.info "AnalyticsSyncWorker #{Account.current.id}, #{parent_association}, id: #{parent_entity_id} not found" and return unless parent_entity
      Account.current.advanced_time_tracking? ? parent_entity.tt_handle_ws_update_for_timesheets : sync(:time_sheets, 'time_sheet', parent_entity)
      sync(:approvals, 'approval', parent_entity) if APPROVAL_PARENTS.include?(parent_association)
      Rails.logger.debug "AnalyticsSyncWorker #{Account.current.id},#{parent_association}, id: #{parent_entity_id} done"
    end

    def sync(association_name, model_name, parent_entity)
      sync_prop = construct_sync_properties(model_name)
      parent_entity.send(association_name).find_each(batch_size: 100) do |entity|
        begin
          entity.send(:push_to_central_v2, entity.collect_properties_v2(sync_prop))
        rescue => e
          Rails.logger.error "AnalyticsSyncWorker #{Account.current.id}, #{association_name} sync, id: #{entity.id} failed, #{e.inspect}"
        end
      end
    end

    def construct_sync_properties(model)
      {payload_type: "#{model}_sync", meta: ANALYTICS_SYNC_META, re_sync: true}
    end
  end
end
