# frozen_string_literal: true
class Cmdb::ApplicationInstallation
  module CentralV2Methods
    extend ActiveSupport::Concern

    FIELDS_TO_SKIP_IN_CENTRAL_PUSH = [:last_used, :usage_data]

    def collect_properties_v2(options = {})
      options[:payload_type] = 'application_installation_sync' if update_only_to_analytics
      params = super(options)
      if raw_sql_action.present?
        bulk_operation_properties(params, options)
      else # operations through active-record
        params.merge!(associations: central_associations) if destroyed?
      end
      params
    end

    def push_to_central_v2(params = collect_properties_v2)
      super(params)
    end

    private

    def bulk_operation_properties(params, options)
      case raw_sql_action
      when 'create'
        dup_obj = dup
        dup_obj[:id] = id
        dup_obj[:created_at] = created_at
        dup_obj[:updated_at] = updated_at
        params[:central_changes][:model_changes] = dup_obj.changes.symbolize_keys.except(*FIELDS_TO_SKIP_IN_CENTRAL_PUSH)
      when 'update'
        # collect_properties_v2 will not be called if discovery operation is raw sql update and only last_used & usage_data is updated from software_usage_service.
        options[:model_changes]['updated_at'][1] = updated_at
        params[:central_changes][:model_changes] = options.delete(:model_changes).symbolize_keys
      when 'destroy'
        params.merge!(associations: central_associations)
      end
    end

    def central_associations
      blueprint.render_as_hash(self, view: :central_associations)
    end

    def central_v2_operation
      raw_sql_action.present? ? raw_sql_action : super
    end

    def collect_model_changes_v2
      super
      @central_changes.except!(*FIELDS_TO_SKIP_IN_CENTRAL_PUSH)
    end

    def push_to_central_v2?
      # If there is no changes or last_used, usage_data alone is updated, skipping that to central push.
      # In the second case last_used, usage_data will be removed in collect_model_changes_v2, remaining will be only updated_at, so checking it explicitly.
      return false if central_v2_operation.eql?(:update) && (@central_changes.empty? || @central_changes.except(:updated_at).empty?)
      true
    end

    def check_model_changes?
      true
    end
  end
end
