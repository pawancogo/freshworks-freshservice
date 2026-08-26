class DynamicNotificationTemplate < ApplicationRecord

	self.table_name = "dynamic_notification_templates"
  self.primary_key = :id

  belongs_to_account
	belongs_to :email_notification, class_name: 'Itil::EmailNotification'
	before_create :set_active_field
	after_save :update_outdated_in_email_notifications, :populate_configuration

	after_destroy :update_outdated_in_email_notifications, :remove_configuration

	CATEGORIES = {
		agent: 1,
		requester: 2
	}

	#languages 
	LANGUAGE_MAP = {
					:cs 		 => 1,
					:da 		 => 2, 
					:de 		 => 3,
					:en 		 => 4,
					:es 		 => 5,
					:fi 		 => 6,
					:fr 		 => 7,
					:it 		 => 8,
					:"ja-JP" 	 => 9,
					:nl 		 => 10,
					:pl 		 => 11,
					:"pt-BR" 	 => 12, 
					:"pt-PT" 	 => 13,
					:"ru-RU" 	 => 14,
					:"sv-SE" 	 => 15,
					:"zh-CN" 	 => 16,
					:ca 		 => 17,
					:hu 		 => 18,
					:id 		 => 19,
					:ko 		 => 20,
					:"nb-NO" 	 => 21,					
					:sk 		 => 22,
					:sl 		 => 23,
					:"es-LA"  	 => 24,
					:tr 		 => 25,
					:vi 		 => 26,
					:ar 		 => 27,
					:et      	 => 28,
					:"cy-GB" 	 => 29,
					:"he"		 => 30,
					:"zh-TW"	 => 31,
					ro: 32,
					"lv-LV": 33,
					uk: 34,
					hr: 35
				  }

	LANGUAGE_MAP_KEY = LANGUAGE_MAP.inject({}) do |value, hash|
		value[hash[1]]=hash[0]
		value
	end
	
	scope :agent_template, -> { where(category: CATEGORIES[:agent]) }
	scope :requester_template, -> { where(category: CATEGORIES[:requester]) }
	scope :for_language, lambda { |language|
		where(language: LANGUAGE_MAP[language.to_sym])
	}
	scope :active, -> { where(active: true) }

	delegate :agent_notification?, :requester_notification?, :notification_type, to: :email_notification

	def update_outdated_in_email_notifications
		email_notification.outdate_email_notification!(category)
	end

	def populate_configuration
		set_instance_config
	end

	def remove_configuration
		set_instance_config
		email_notification.remove_configuration
	end

	def set_active_field
		self.active = true
	end

	class << self # class methods
		def deactivate!(language)
			removed_notifications = self.for_language(language)
			removed_notifications.update_all(:active => false)
		end	

		def activate!(language)
			added_notifications = self.for_language(language) 
			added_notifications.update_all(:active => true)
		end	


		def delete_templates_of_languages(languages)
			languages = languages.map { |language| LANGUAGE_MAP[language.to_sym] }
			where("language in (?)",languages).destroy_all
		end

	end

	private

	def set_instance_config
		email_notification.a_notification = category.eql?(CATEGORIES[:agent])
		email_notification.dynamic_language = LANGUAGE_MAP_KEY[language].to_s
	end
end
