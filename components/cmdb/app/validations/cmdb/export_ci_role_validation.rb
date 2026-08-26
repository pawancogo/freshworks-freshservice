# frozen_string_literal: true

module Cmdb
  class ExportCiRoleValidation
    def valid?(ws_id)
      return false unless export_privilege?
      return true if single_or_global_ws(ws_id) || privileged_ws_ids.include?(ws_id)
    end

    def privileged_ws_ids
      User.current.user_workspace_ids(:export_ci)
    end

    def extract_workspace_id(filter_hash)
      ws_filter = filter_hash.select { |filter| filter['condition'] == 'workspace_id' }
      ws_filter.first['value'].to_i if ws_filter.present?
    end

    private

    def single_or_global_ws(ws_id)
      ws_id.nil?
    end

    def export_privilege?
      privileged_ws_ids.present?
    end
  end
end
