class Cmdb::ContractType < ApplicationRecord
	include Itil::SaveModelChanges
	include Contract::Cache::ContractType
	include Itil::RestrictIfDefault
	include ::UtilityConcerns::CentralService

	self.table_name = "cmdb_contract_types"

	belongs_to_account

	validates_presence_of :name
	validate :check_for_uniqueness

	xss_sanitize  :only => [:name,:description], :plain_sanitizer => [:name,:description]

	before_destroy :check_for_contracts

	has_many :cmdb_contracts, :class_name => "Cmdb::Contract", :foreign_key => :contract_type, :primary_key => :contract_type_id
	acts_as_custom_form :custom_field_class => "Cmdb::ContractTypeField",
                        :custom_fields_cache_method => :custom_contract_type_fields

  after_commit :clear_contract_types_cache
  after_commit :clear_contract_type_cache

  after_commit :reload_type, on: :create
    
	after_commit :check_and_update_indices, on: :update

  central_publishable central_target: :contract_type, blueprint: Contract::ContractTypeBlueprint
	
  	def contract_fields
    	# fetching just once per request, reducing memcache calls
    	@contract_fields ||= contract_type_fields_from_cache(self)
  	end

  	def contract_renewal_fields
  		contract_fields.select{ |cf| cf.visible_in_renewal }
  	end

	def custom_contract_type_fields
		contract_fields.select{ |cf| cf.custom_field? }
	end

	def warranty_type?
		contract_type_id == Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:warranty]
	end

  def collect_properties_v2(options = {})
    params = super(options)
    # added for auditlog global filter in workspaces
    params[:central_properties][:workspace_filter] ||= Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    params
  end

	private

	def check_for_contracts
		unless cmdb_contracts.empty?
			errors.add(:base, I18n.t('cmdb.contract_type.delete_issue'))
			throw(:abort)
		end
	end

	def check_for_uniqueness
		unique = true
		cmdb_contract_types_from_cache.each do |t|
			unique = (t.contract_type_id == self.contract_type_id) and break if t.name.downcase == self.name.downcase
		end
		self.errors.add(:base, I18n.t('cmdb.contract_type.name_exists')) and return false unless unique
	end

	def check_and_update_indices
		Sharding.run_on_replica do
			cmdb_contracts.find_in_batches { |batch| batch.each { |contract| contract.send_to_esv2_and_central } } if model_changes.include?(:name)
		end
	end

	def clear_contract_types_cache
		clear_cmdb_contract_types_cache
	end

  def clear_contract_type_cache
    clear_contract_type_by_id_cache
  end

	def reload_type
		self.reload if contract_type_id.nil?
	end

end
