# frozen_string_literal: true
class Cmdb::Client::LastAuditDateUpdater
  attr_reader :discovery_service, :data_hash

  def initialize(data_hash, discovery_tool_id, discovery_service)
    @data_hash = data_hash
    @discovery_tool_id = discovery_tool_id
    @discovery_service = discovery_service
  end

  def update_date
    case discovery_service
    when :probe
      SidekiqWorker.enqueue(Cmdb::ProbeWorker, { params: data_hash, probe_id: @discovery_tool_id, sync: 'asset-audit' } )
    when :scan_agent
      # Commenting this section as we are not implementing asset_audit for agent
    else
    end
  end
end
