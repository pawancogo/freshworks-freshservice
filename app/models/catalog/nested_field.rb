class Catalog::NestedField < ApplicationRecord

  include Itil::SaveModelChanges
  include Itil::FactoryReports::SchemaChangePublisher
	self.table_name = "catalog_nested_fields"

	
  belongs_to_account
  belongs_to :catalog_item_field, :class_name => "Catalog::ItemField", :foreign_key => :item_field_id

  validates_presence_of :name
  # index_catalog_nested_fields_on_account_id_and_name - need to alter index to add item_field_id in unique constraint as well
  validates_uniqueness_of :name, :scope => [:account_id,:item_field_id]

  def dom_type
    "dropdown_blank"
  end

  def field_name
    name
  end

  def schedule_reset_job
    args = {
      :nested_field_id => self.id,
      :col_array => [self.column_name],
      :dom_type => self.dom_type
    }
    SidekiqWorker.enqueue(NullifyCustomFields::CatalogItem, args)
  
	end
end
