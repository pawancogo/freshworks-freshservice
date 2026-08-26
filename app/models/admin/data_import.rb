class Admin::DataImport < ApplicationRecord
  self.primary_key = :id

  include Import::CommonFunctions

	after_destroy :clear_import_queues, if: :zendesk_import?

  self.table_name =  "admin_data_imports"    
  
  belongs_to_account
  
  has_many :attachments,
    :as => :attachable,
    :class_name => 'Helpdesk::Attachment',
    :dependent => :destroy
    
  IMPORT_TYPE = {zendesk: 1, contact: 2, agent: 4,
    freshservice: 97, csv: 98, freshdesk: 99, config_items: 100, employee_onboarding: 101, locations: 102, products: 103, vendors: 104, business_object: 108, departments: 109, workspaces: 110 }

  IMPORT_ID_TYPE = {1 => :zendesk, 2 => :contact, 4 => :agent, 97 => :freshservice, 98 => :csv, 99 => :freshdesk, 100 => :config_items, 101 => :employee_onboarding, 102 => :locations, 103 => :products, 104 => :vendors, 108 => :business_object}

  ZEN_IMPORT_STATUS = { :started => 1 , :completed => 2 }

  scope :admin_imports, -> { where(account_id: Account.current.id, source: IMPORT_TYPE.fetch_values(:zendesk, :freshservice, :csv, :freshdesk)) }

 private

	  def zendesk_import?
      IMPORT_TYPE.fetch_values(:zendesk, :freshservice, :csv, :freshdesk).include?(source)
	  end

end
