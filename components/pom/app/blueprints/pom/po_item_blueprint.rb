class Pom::PoItemBlueprint < ApplicationBlueprint
  view :public_api_show do
    field :item_type_id, name: :item_type
    field :name, name: :item_name
    fields :id, :item_id, :description
    field :cost do |obj|
      obj.cost.to_s.to_f
    end
    field :ordered, name: :quantity
    field :received do |obj|
      obj.received.to_i
    end
    field :tax_percentage do |obj|
      obj.tax.to_s.to_f
    end
    field :total_cost do |obj|
      obj.total.to_s.to_f
    end
    fields :created_at, :updated_at
  end

  view :central_skeleton do
    field :name, name: :item_name
    fields :id, :description, :purchase_order_id
    field :cost, name: :item_cost do |obj|
      obj.cost.to_s.to_f
    end
    field :ordered
    field :received do |obj|
      obj.received.to_i
    end
    field :tax_percentage do |obj|
      obj.tax.to_s.to_f
    end
    field :total_cost do |obj|
      obj.total.to_s.to_f
    end
    fields :created_at, :updated_at
  end

  view :inventory_summary do
    field :item_id, name: :id
    field :name
    field :item_type_id, name: :item_type
  end
end
