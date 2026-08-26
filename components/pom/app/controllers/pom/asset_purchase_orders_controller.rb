class Pom::AssetPurchaseOrdersController < Pom::ReverseAssociationController
  private

  def blueprint_name
    :private_api_assoc_with_po
  end

  def root_name
    :purchase_orders
  end

  def type_name
    :asset
  end

  def additional_priv
    :manage_ci
  end
end
