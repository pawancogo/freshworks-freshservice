class Cmdb::AdUserFieldMapping < ApplicationRecord
  	include Itil::RestrictIfDefault

	belongs_to_account
	has_many :probes, :class_name => 'Itil::Probe'

	validates_presence_of :name
	validates_uniqueness_of :name, scope: [:account_id], case_sensitive: false, message: Proc.new { "^#{I18n.t('admin.workflow.name_taken')}" }

	xss_sanitize  only: [:name, :description], plain_sanitizer: [:name, :description]

	scope :default_mappings, -> { where(is_default: true) }
	before_destroy :check_if_used
	before_update :restrict_if_default
	after_update :set_users_import_notification
		

	def fields_map
		val = read_attribute(:fields_map)
		val.is_a?(String) ? JSON.parse(val) : val
	end

	def fields_map=(value)
		if value
			value.each {|k,v| value[k] = RailsFullSanitizer.sanitize(v) }
			write_attribute(:fields_map, value.to_json)
		end
	end

	def ad_user_attributes
		ad_attributes = fields_map.values
		matcher = /Address\s+\(.+\)/.match(ad_attributes.to_s)
		address = matcher[0] if matcher
		ad_attributes = ad_attributes + Cmdb::Constants::AD_USER_ADDRESS_ATTRIBUTES - [address] if address
		ad_attributes.uniq.delete_if{|attr| attr.eql?("")}
	end

	private

		def check_if_used
			if Itil::Probe.find_by(ad_user_field_mapping_id: id)
				errors.add(:base, I18n.t('ad_user_field_mapping.destroy.associated'))
				throw(:abort)
			end
		end

		def set_users_import_notification
			if fields_map_changed?
				probe_ids = Itil::Probe.where(ad_user_field_mapping_id: self.id).pluck(:id)
				probe_ids.each{ |probe_id| 
					$redis_others.set(Itil::RedisKeys::NOTIFY_AD_USER_SYNC % {account_id: self.account_id, probe_id: probe_id}, 1)
				}
			end
		end
end