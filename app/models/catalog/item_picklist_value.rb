class Catalog::ItemPicklistValue < ApplicationRecord

  self.table_name = "catalog_item_picklist_values"


  belongs_to_account
  belongs_to :pickable, polymorphic: true
  has_many :sub_picklist_values, -> { 
    where("catalog_item_picklist_values.account_id = #{Account.current.id}").order(:position)
  }, as: :pickable, class_name: 'Catalog::ItemPicklistValue', dependent: :destroy
  
  validates_presence_of :value
  validates_uniqueness_of :value, scope: [:account_id, :pickable_id, :pickable_type], if: -> { pickable_id.present? }

  def choices=(c_attr)
    sub_picklist_values.clear
    c_attr.each_with_index do |c, index|
      if c.size > 2 && c[2].is_a?(Array)
        sub_picklist_values.build({:value => c[0], :position => index+1, :choices => c[2]})
      else
        sub_picklist_values.build({:value => c[0], :position => index+1})
      end
    end
  end

  def choices
    sub_picklist_values.collect { |c| [c.value, c.value]}
  end

end
