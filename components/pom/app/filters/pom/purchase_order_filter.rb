# frozen_string_literal: true

module Pom
  class PurchaseOrderFilter < Wf::Filter
    include CustomFilter
    MODEL_NAME = "Pom::PurchaseOrder"

    DEFAULT_FILTER_COLUMNS = {
      vendor_id: { container: :dropdown },
      d42_vendor_id: { container: :dropdown },
      department_id: { container: :dropdown },
      status_id: { container: :dropdown },
      user_id: { container: :dropdown },
      created_at: { container: :time },
      expected_delivery_date: { container: :time },
      total_cost: { container: :numeric },
      workspace_id: { container: :numeric },
      'purchase_order_associations.item_id': { container: :numeric }
    }.freeze

    ASSOCIATION_JOINS = {
      device_id: :purchase_order_devices,
      part_id: :purchase_order_parts
    }.freeze

    def deserialize_from_params(params)
      @conditions = []
      @base_table = MODEL_NAME.constantize
      @additional_joins = []
      @device_id = params[:device_id]
      @part_id = params[:part_id]

      self.model_class_name = MODEL_NAME
      @page = params[:wf_page]
      @per_page = params[:wf_per_page]
      @order_type = params[:order_type]
      @order_by = params[:order_by]
      self.name = params[:filter].to_s.strip unless params[:filter].blank?

      action_hash = params[:filter]

      action_hash.each do |filter|
        filter['condition'] = 'd42_vendor_id' if filter['condition'] == 'vendor_id' && Account.current.itam_powered_from_device42?
        add_condition(filter["condition"], filter["operator"].to_sym, filter["value"])
      end

      # Add conditions for device_id or part_id if present
      add_association_conditions

      self
    end

    def results
      @order_clause = { "#{table_name}.#{@order_by}" => @order_type }
      @results ||= begin
        handle_empty_filter!
        Pom::PurchaseOrder.joins(join_clause).where(sql_conditions).order(@order_clause).paginate(page: @page, per_page: @per_page)
      end
    end

    def definition
      @definition ||= begin
        defs = {}
        DEFAULT_FILTER_COLUMNS.each do |field, field_info|
          defs[field] = Hash[*get_all_operators_for(field_info[:container]).map { |op| [op, field_info[:container]] }.flatten]
        end
        defs
      end
    end

    def get_all_operators_for(container)
      containers = Wf::Config.data_types[:purchase_order_filters][container]
      container_klass = Wf::Config.containers[containers.first].constantize
      container_klass.operators
    end

    private

    def add_association_conditions
      if @device_id.present?
        @additional_joins << :device_id
        add_condition('purchase_order_associations.item_id', :is, @device_id)
      elsif @part_id.present?
        @additional_joins << :part_id
        add_condition('purchase_order_associations.item_id', :is, @part_id)
      end
    end

    def join_clause
      associations = []
      @additional_joins.each do |join_key|
        associations << ASSOCIATION_JOINS.try(:[], join_key)
      end
      associations
    end
  end
end
