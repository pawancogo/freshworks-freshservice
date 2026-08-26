class Catalog::ItemFormFieldChoice
  extend Stores::FieldChoice
  stores_field_choice
  include ::Formserv::CentralService
  include ::FormFieldConcerns::FieldChoiceConfiguration


  central_publishable central_target: :catalog_item_picklist_value, blueprint: Catalog::ItemFormFieldChoiceBlueprint, formserv: true

  after_delete :push_to_central, if: :field_id
  attr_accessor :fs_parent_field, :label

  private

  def set_internal_name
  end

  def push_to_central
    self.central_v2_operation = :destroy
    push_to_central_v2
  end
end
