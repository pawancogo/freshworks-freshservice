# frozen_string_literal: true
module Asset::AssociationHelper
  UNRESOLVED_ISSUES_TIME_WINDOW = 30
  REQ_ASSOC_VS_TABLE_NAME = { tickets: 'helpdesk_tickets', problems: 'itil_problems', itil_changes: 'itil_changes', releases: 'itil_releases'}

  REQ_ASSOC_VS_TABLE_NAME.each do |association, model|
    define_method("unresolved_#{association}_count".gsub('itil_', '')) do
      updated_at = (Time.now - UNRESOLVED_ISSUES_TIME_WINDOW.days).utc
      send(association.to_s).unresolved.where(ActiveRecord::Base.send(:sanitize_sql_array, [ "#{model}.updated_at > ?", updated_at ])).count
    end

    define_method("unresolved_#{association}".gsub('itil_', '')) do
      updated_at = (Time.now - UNRESOLVED_ISSUES_TIME_WINDOW.days).utc
      send(association.to_s).includes(:requester).unresolved.where(ActiveRecord::Base.send(:sanitize_sql_array, [ "#{model}.updated_at > ?", updated_at ])).order(updated_at: :desc)
    end
  end

  def open_incidents_count(ids, scope)
    inc_count_asset_map = {}
    ids.each_slice(1000).each do |batch|
      scope.joins("INNER JOIN helpdesk_tickets ON cmdb_requests.account_id = helpdesk_tickets.account_id AND cmdb_requests.requestable_type = 'Helpdesk::Ticket' AND cmdb_requests.requestable_id = helpdesk_tickets.id")
          .select('item_id, count(helpdesk_tickets.id) as incidents_count')
          .where(['cmdb_requests.item_id IN (?) AND helpdesk_tickets.ticket_type = ? AND helpdesk_tickets.status NOT IN (?) AND helpdesk_tickets.updated_at > ?', batch, TicketConstants::ALL_TICKET_TYPES[0], Helpdesk::Ticket::RESOLVED_STATUSES, (Time.zone.now - UNRESOLVED_ISSUES_TIME_WINDOW.days).utc])
          .group(:item_id)
          .each { |rec| inc_count_asset_map[rec.item_id] = rec.incidents_count }
    end
    inc_count_asset_map
  end

  def open_incidents_count_for_assets(asset_ids)
    open_incidents_count(asset_ids, Account.current.cmdb_requests)
  end

  def open_incidents_count_for_services(service_ids)
    open_incidents_count(service_ids, Account.current.cmdb_impacted_service_requests)
  end

  def conditions(stream, parent_nodes_by_type)
    cond_params = []
    cond = [ String.new(stream.eql?('up') ? Asset::RelationshipConstants::UPSTREAM_DB_CONDITION : Asset::RelationshipConstants::DOWNSTREAM_DB_CONDITION) ]
    different_node_types = parent_nodes_by_type.size
    if stream.eql?('up')
      (different_node_types - 1).times { cond[0] << ' OR ' + Asset::RelationshipConstants::UPSTREAM_DB_CONDITION }
    else
      (different_node_types - 1).times { cond[0] << ' OR ' + Asset::RelationshipConstants::DOWNSTREAM_DB_CONDITION }
    end
    parent_nodes_by_type.each do |type, nodes|
      cond_params << type
      cond_params << nodes
    end
    cond.concat(cond_params)
  end
end
