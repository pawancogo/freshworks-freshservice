class Cmdb::Finance::Depreciation < ApplicationRecord
  include ::InstanceManagementConcerns::SandboxConcern
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include ::UtilityConcerns::CentralService

	self.table_name = "cmdb_finance_depreciations"

	attr_accessor :years
	alias_attribute :configuration_label, :name
	
	xss_sanitize :only => [:name,:description], :plain_sanitizer => [:name,:description]

	belongs_to_account
	has_many :itil_products, :class_name => "Itil::Product"
	has_many :cmdb_config_items, :class_name => "Cmdb::ConfigItem"

	validates_presence_of :name
	validates_uniqueness_of :name, :scope => :account_id, :case_sensitive => false
	validates_numericality_of :months
	validates_inclusion_of :depreciation_type, :in => Cmdb::CmdbHelper::DEPRECIATION_TYPE_OPTIONS_BY_TOKEN.values

	before_validation :ensure_months
	before_destroy :check_for_associated_cis

	central_publishable central_target: :depreciation, blueprint: Asset::DepreciationBlueprint

	handle_sandbox_operation
	populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }

	class << self
		def depreciation_options
			Cmdb::CmdbHelper::DEPRECIATION_TYPE.map { |i| [I18n.t(i[1]), i[2]] }
		end

		def depreciation_key_options
			Hash[*Cmdb::CmdbHelper::DEPRECIATION_TYPE.map { |i| [i[2], I18n.t(i[1])] }.flatten]
		end
	end

	private

	def collect_properties_v2(options = {})
    params = super(options)
    # added for auditlog global filter in workspaces
    params[:central_properties][:workspace_filter] ||= Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    params
  end

	def ensure_months
		self.months = years.to_i*12 if years
	end

	def check_for_associated_cis
		if account.config_items.where(depreciation_id: id).first || account.itil_products.where(depreciation_id: id).first
			errors.add(:base, I18n.t("cmdb.depreciation.delete.failed", depreciation_name: name))
			throw(:abort)
		end
	end

	def diff_allowed
		Account.current.sandbox_assets?
	end

	def reverse_syncable?
		return false unless Account.current.sandbox_assets?
		super
	end

  def config_module_type
    :AssetDepreciationConfiguration
  end
end
