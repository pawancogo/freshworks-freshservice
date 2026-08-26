# frozen_string_literal: true
class Change::ImpactedServiceAnalyser < BaseWorker
  sidekiq_options queue: :impacted_service_analyser

  RELATIONSHIP_ATTRS = {
    upstream: {
      assoc: :primary,
      key: :primary_id,
      impact: :impacts_upstream?
    },
    downstream: {
      assoc: :secondary,
      key: :secondary_id,
      impact: :impacts_downstream?
    }
  }

  def perform(args)
    pre_process(args)
    process
  rescue => e
    log_exception(e)
  end

  private

  def pre_process(args)
    args.deep_symbolize_keys!
    # Setting system user for activities, for wf_trigger handled with param :impacted_service_analyser ( check CommonWorkflowUtil#enqueue_itil_workflow_job)
    set_system_user
    initialize_variables(args)
  end

  def process
    add_impacted_services
    remove_impacted_services
    associate_services
  end

  def initialize_variables(args)
    @args = args
    @item = load_item(args[:id])
    @services = (args[:refresh] ? @item.cmdb_impacted_service_requests.where(added_by: Cmdb::Request::ADDED_BY[:user]) : @item.cmdb_impacted_service_requests).index_by(&:item_id)
  end

  def load_item(id)
    current_account.itil_changes.find(id)
  end

  def add_impacted_services
    find_cis_in_batches(added_ci_ids) do |item|
      find_mul_lev_impacted_services(item).each { |id| @services[id] = true }
    end
  end

  # optimize nested Loops in next phase.
  def remove_impacted_services
    find_cis_in_batches(@args[:assets_removed]) do |item|
      find_mul_lev_impacted_services(item).each { |id| @services.delete(id) if added_by_impacted_service_analyser?(id) }
    end
  end


  def added_ci_ids
    @args[:refresh] ? @item.cmdb_requests.collect(&:item_id) : @args[:assets_added]
  end

  def find_cis_in_batches(item_ids)
    current_account.config_items.where(id: item_ids).
      includes(ci_relationships: [:relationship, :secondary], reverse_ci_relationships: [:relationship, :primary]).find_each( batch_size: 100 ) do |item|
      yield item
    end
  end

  def find_mul_lev_impacted_services(item)
    (Asset::Services::ImpactedServiceRelationsProcessor.new({ root: item, node_type: item.class.to_s, level: Cmdb::CmdbConstants::CMDB_REQUEST_IMPACT_ANALYZER_MAX_ANALYSIS_LEVEL }).find_impacted_services || []).map { |x| x[:asset_id] }
  end

  # Handled both upstream and downstream relationships.
  def remove_services_helper(relationship, direction_attrs)
    return unless relationship.send(direction_attrs[:assoc]).is_a?(Cmdb::ConfigItem)
    @services.delete(relationship.send(direction_attrs[:key])) if relationship.send(direction_attrs[:impact]) && added_by_impacted_service_analyser?(relationship.send(direction_attrs[:key]))
  end

  def add_services_helper(relationship, direction_attrs)
    return unless relationship.send(direction_attrs[:assoc]).is_a?(Cmdb::ConfigItem)
    @services[relationship.send(direction_attrs[:key])] = true if relationship.send(direction_attrs[:impact]) && relationship.send(direction_attrs[:assoc]).services?
  end

  def associate_services
    attrs = {
      'type' => Cmdb::Request::ITEM_TYPE[:cmdb_service],
      'item_ids' => @services.keys.join(','),
      'delete_existing_services' => true,
      'added_by' => Cmdb::Request::ADDED_BY[:impacted_service_analyser]
    }
    @item.update!(cmdb_requests_attributes: attrs)
  end

  def added_by_impacted_service_analyser?(item_id)
    return false if @services[item_id] == true # shouldn't remove the service that added in the current transaction.
    @services[item_id]&.added_by_impacted_service_analyser?
  end

  def current_account
    @account ||= Account.current
  end

  def set_system_user
    current_account.system_user_from_cache&.make_current
  end

  def log_exception(exception)
    Rails.logger.tagged("ImpactedServiceAnalyser-#{current_account.try(:id)}") { Rails.logger.error "Exception Occurred: #{self.class.name}: #{exception.message} \nBacktrace: #{exception.backtrace.join('\n')}" }
  end
end
