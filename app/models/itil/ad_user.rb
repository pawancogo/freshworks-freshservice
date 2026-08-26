class Itil::AdUser < ApplicationRecord

	self.table_name = "itil_ad_users"


	belongs_to_account
	belongs_to :user
	belongs_to :itil_domain, -> { where(domain_source: Itil::Domain::DOMAIN_SOURCE[:adsync]) }, class_name: "Itil::Domain", foreign_key: "domain_id"

	validates_uniqueness_of :login_name, :scope => [:account_id, :domain_id]
	validates_presence_of :domain_id, :login_name
end
