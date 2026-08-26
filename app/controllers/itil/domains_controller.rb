# frozen_string_literal: true
class Itil::DomainsController < ApiApplicationController
  def index
    super
    options = {view: :public_api_index, root: :domains}
    options[:meta] = construct_meta if private_api?
    render_view(Itil::DomainBlueprint, @items, 200, options)
  end

  def scoper
    Itil::Domain
  end

  def load_objects(items = scoper)
    order_by = params[:order_by].try(:to_sym)
    order_type = params[:order_type].try(:to_sym)
    filter_params = {
                     order_type: Itil::DomainConstants::ORDER_TYPE_MAPPING.fetch(order_type, Itil::DomainConstants::DEFAULT_DOMAIN_ORDER_TYPE),
                     order_by: Itil::DomainConstants::ORDER_BY_MAPPING.fetch(order_by, Itil::DomainConstants::DEFAULT_DOMAIN_ORDER_BY), }

    filter_params[:filter] = ActiveSupport::JSON.decode(params[:filter]) if params[:filter].present? && params[:filter] != 'all'
    @items = items.filter_records(params: filter_params, filter: 'Itil::Filters::DomainFilter')
    super(@items)
  end

  def construct_meta
    meta_hash = {}
    meta_hash[:total_count] = @items.count if private_api?
    meta_hash
  end

  def validate_filter_params
    super('filter')
  end
end
