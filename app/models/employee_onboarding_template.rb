class EmployeeOnboardingTemplate < ApplicationRecord

	include ::Itil::Template

	xss_sanitize only: [:name], html_sanitize: [:name]

	validates_presence_of :name

	validates_uniqueness_of :name, scope: [:account_id, :template_type], case_sensitive: false

	before_destroy :restrict_parent_destroy

	before_save :sanitize_template_data
	
	default_scope { order(parent_template_id: :desc, id: :asc) }

	def self.parent_template
		find_by(parent_template_id: 1, template_type: PARENT_TEMPLATES[:onboarding])
	end

	#parent_template_id for ---> parent_template(1), child_template(0)
	def is_parent_template?
   	parent_template_id == 1
	end

	def get_field_data
		template_data[:field_data]
	end

	def get_item_data
		account.service_catalog_enabled? ? template_data[:custom_data][:items] : []
	end
	
	def group_id
		template_data.dig(:custom_data,:group_id)
	end
	
	private

	def restrict_parent_destroy
		if is_parent_template?
			self.errors.add(:base, 'Parent template cannot be deleted')
			throw(:abort)
		end
	end

	def sanitize_template_data 
	   sanitize_hash_values template_data
	end

end



