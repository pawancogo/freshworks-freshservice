class Itil::ProductType < ApplicationRecord

  include Cmdb::CmdbConstants

	self.table_name = "itil_product_types"
    #associations
	belongs_to_account 
	has_many :products, :class_name => "Itil::Product"
  belongs_to :ci_type, :class_name => "Cmdb::CiType"

  before_destroy :check_for_associated_products
	
  #constants
  BASE_CI_TYPES = {
    :hardware => CI_TYPES[:hardware], :software => CI_TYPES[:software], :consumable => CI_TYPES[:consumable]
  }

  #validations
  validates_presence_of :name
  validates_uniqueness_of :name, :scope => [:account_id], :case_sensitive => false, 
                                      :message => I18n.t('itil.product_type.duplicate_title')

  private

  def check_for_associated_products
    errors.add :base, I18n.t('itil.product_type.delete_issue') and return false unless products.blank?
  end

end
