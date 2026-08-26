class Integrations::CloudService < ApplicationRecord
	self.table_name = "cloud_services"

	belongs_to_account
	validates_presence_of :name
	validates_uniqueness_of :name, :scope => [:account_id,:service_type], :case_sensitive => false
	attr_accessor :cname, :type
	
	SERVICE_TYPE = {aws: 1, cloudwatch: 2, okta: 3, azure_ad: 4, gsuite: 5}


	def self.enable_integration(account,app_name)
	  ins_app = installed_app account, app_name
	  if ins_app.blank?
	    ins_app = account.installed_applications.build
	    ins_app.application = @application
	    ins_app.configs = { check: true } # To enable Edit control for native apps when there is no config value
	    ins_app.save!
	  end
	end

	def self.disable_integration(account,app_name)
    ins_app = installed_app account,app_name
    ins_app.destroy if ins_app
  end	

  def self.installed_app(account,app_name)
  	@application = Integrations::Application.available_apps(account.id).find_by(name: app_name)
  	account.installed_applications.find_by(application_id: @application)
  end
  def options
    val = read_attribute(:options)
    val.is_a?(String) ? JSON.parse(val) : val
  end

  def options=(value)
    write_attribute(:options,value.to_json)
  end

  def enable_app
  	Integrations::CloudService.enable_integration(account, type) if cname && account.send(cname).first.id == self.id
  end

  def disable_app
  	Integrations::CloudService.disable_integration(account, type) if cname && !account.send(cname).exists?
  end

	def set_service_type
    self.service_type = SERVICE_TYPE[type.to_sym]
	end
end
