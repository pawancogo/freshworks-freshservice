class Cmdb::ApplicationInstallation < ApplicationRecord
  include Itil::SaveModelChanges
  include ::UtilityConcerns::CentralService
  include Software::SoftwareUsageCalculator
  include Asset::ActivityActorConcern

	self.table_name = "cmdb_application_installations"
	self.primary_key = :id

	SOURCE = {
		user: 1,
		discovery: 2
	}.freeze

  concerned_with :central_v2_methods
  include ::Cmdb::ApplicationInstallation::CentralV2Methods

  attr_accessor :raw_sql_action, :bulk_operation, :update_only_to_analytics

	belongs_to_account
	belongs_to :application, class_name: "Cmdb::Application"
	belongs_to :config_item, class_name: "Cmdb::ConfigItem"

	before_save :strip_time_from_installed_date

	after_create :update_application_install_count, unless: :bulk_operation
	after_destroy :update_application_install_count, unless: :bulk_operation
	after_commit :mark_application_for_resync, on: [:create, :destroy], unless: :bulk_operation

	delegate :name, :used_by, :used_by_email, :department_name, to: :config_item, prefix: :device
	delegate :name, :status_name, to: :application, prefix: :application

	validates_presence_of :application_id, :config_item_id, :source

	handle_record_not_unique(index: "index_cmdb_app_installations_on_acc_id_item_id_and_app_id", message: {
		base: [ message: I18n.t('cmdb.applications.errors.installation_present'), code: :application_installation_present ]
	})

  central_publishable central_target: :cmdb_application_installation, blueprint: Software::ApplicationInstallationBlueprint

	def get_user
		user_hash = {}
		if self.config_item.user
			user = self.config_item.user
			user_hash[:id] = user.id 
			user_hash[:name] = user.name
			user_hash[:email] = user.email 
			user_hash[:mobile] = user.mobile
			user_hash[:phone] = user.phone
		end
		user_hash
	end

	def get_department
		self.config_item.department ? (Itil::DepartmentBlueprint.render_as_hash self.config_item.department, view: :associated_skeleton) : {}
	end

	def mark_application_for_resync
		application&.mark_for_resync
	end

	def strip_time_from_installed_date
		self.installed_date = installed_date.utc.to_date.to_datetime if installed_date.present?
	end

	def application_base
		Cmdb::ApplicationBase.new(application || Cmdb::Application.unscoped.find_by(account_id: account_id, id: application_id))
	end

	def update_application_install_count
		application&.update_installations_count
	end
end
