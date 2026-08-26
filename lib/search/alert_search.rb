# frozen_string_literal: true
module Search
  module AlertSearch
    def get_alert_search_filter(c_hash)
      return [] if c_hash.nil? || @current_options[c_hash[:condition].to_s].nil?
      case c_hash[:condition]
      when :asset_id
        get_asset
      when :integration_id
        get_integration.map { |hsh| hsh.symbolize_keys }
      when :workspace_id
        get_workspace_id
      else
        # It gets the values of tags and resource from c_hash[:condition]
        get_text_value(c_hash[:condition])
      end
    end

    private

    def get_asset
      asset_ids = @current_options["asset_id"]&.split(','); return [] if asset_ids.blank?
      Account.current.config_items.where(display_id: asset_ids).to_a
    end

    def get_integration
      response = Ams::ProxyService.new({}, "#{Ams::Constants::CHANNEL_ENDPOINTS[:integrations]}?ids=#{@current_options["integration_id"]}", :GET).perform
      selected_integrations = JSON.parse(response.body)["integrations"]
      return [] if selected_integrations.blank?
      selected_integrations
    end

    def get_workspace_id
      selected_workspace = Account.current.workspaces_from_cache_by_display_ids[@current_options["workspace_id"].to_i]
      return [] if selected_workspace.blank?
      [selected_workspace]
    end

    def get_text_value(condition)
      @current_options[condition.to_s]&.to_s&.split(',')&.map { |con| { id: con, name: con } }
    end
  end
end
