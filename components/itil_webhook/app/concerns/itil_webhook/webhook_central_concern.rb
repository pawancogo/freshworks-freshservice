# frozen_string_literal: true
module ItilWebhook
  module WebhookCentralConcern
    extend ActiveSupport::Concern

    included do
      cattr_accessor :webhook_blueprint, :webhook_view
    end

    module ClassMethods
      def webhook_publishable(options = {})
        commit_options = {
          if: :eligible_for_webhook?
        }
        commit_options.merge!(on: options.delete(:on)) if options[:on]
        after_commit :push_to_central_for_whaas_external, commit_options

        class_variable_set(:@@webhook_blueprint, options.delete(:blueprint))
        class_variable_set(:@@webhook_view, options.delete(:view))
      end
    end

    def eligible_for_webhook?(event_name = get_webhook_complete_event)
      workspace.webhooks_from_cache[event_name].present?
    end

    def get_webhook_complete_event
      get_parent_class_name.nil? ?
        get_webhook_payload_type(class_name)
        : "#{get_webhook_payload_type(class_name)}###{convert_class_name_to_demodulized_simple(get_parent_class_name)}"
    end

    def push_to_central_for_whaas_external(update_params = collect_model_changes_for_webhook)
      return unless update_params.is_a?(Hash) && update_params.except(:updated_at).present?
      action_epoch_time = Time.now.utc
      euid = event_uuid || generate_event_id
      params = get_params_for_whaas_external(action_epoch_time, euid, update_params)
      SidekiqWorker.enqueue(ItilWebhook::WhaasCentralWorker, params)
      FsLogger.central("euid:#{euid}-#{params[:event_full_type]},ruid:#{Thread.current[:message_uuid]},a:#{Account.current.id},ws_id:#{workspace_id},id:#{id},pl:#{get_webhook_payload_type(class_name)}")
    end

    def get_params_for_whaas_external(action_epoch_time, euid, update_params)
      {
        update_params: update_params,
        workspace_id: try(:workspace_id) || workspace.display_id,
        cls_name: class_name,
        id: id,
        parent_cls_name: get_parent_class_name,
        parent_id: get_parent_id,
        payload_type: get_webhook_payload_type_external(class_name),
        payload_subtype: convert_class_name_to_demodulized_simple(get_parent_class_name),
        event_full_type: get_webhook_complete_event,
        processing_needed_for_update: @processing_needed_for_update,
        action_epoch: action_epoch_time.to_f,
        event_uuid: euid,
        event_timestamp: action_epoch_time.iso8601(3),
        event_info: event_info_for_central_v2
      }
    end

    def collect_model_changes_for_webhook
      @central_changes_for_webhook ||= {}
      @central_changes_for_webhook.merge!(@model_changes.clone) unless @model_changes.nil?
      if saved_changes?
        @central_changes_for_webhook.merge!(saved_changes.symbolize_keys)
      else
        @central_changes_for_webhook.merge!(changes.symbolize_keys)
      end
      @processing_needed_for_update = true
      @central_changes_for_webhook
    end

    def get_parent_class_name
      # to de defined by child modules like note/assets etc..
      # define by sending parent.class.name
      nil
    end

    def get_parent_id
      # to de defined by child modules like note/assets etc..
      # define by sending parent.id
      nil
    end

    def convert_class_name_to_demodulized_simple(class_name)
      class_name && class_name.demodulize.downcase
    end

    def get_webhook_payload_type(cls_name)
      return if cls_name.blank?
      cls_name = convert_class_name_to_demodulized_simple(cls_name)
      if transaction_include_any_action?([:create])
        "#{cls_name}_create"
      elsif destroyed?
        "#{cls_name}_destroy"
      else
        "#{cls_name}_update"
      end
    end

    def get_webhook_payload_type_external(cls_name)
      return if cls_name.blank?
      "#{get_webhook_payload_type(cls_name)}_external"
    end

    def convert_col_name_to_human_read_map_in_webhook_payload(mapper)
      mapper.each do |col_name, human_read_name|
        val = @central_changes_for_webhook.delete(col_name)
        @central_changes_for_webhook[human_read_name] = val if val.present?
      end
      @central_changes_for_webhook
    end
  end
end
