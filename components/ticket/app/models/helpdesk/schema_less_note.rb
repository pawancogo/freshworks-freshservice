class Helpdesk::SchemaLessNote < ApplicationRecord

	include RabbitMq::Publisher
	# Including this because we are doing business hour calculation in rabbitmq for reports
	include BusinessHoursCalculation

	self.table_name =  :helpdesk_schema_less_notes
	self.primary_key = :id

	alias_attribute :header_info, :text_nc01
	alias_attribute :category, :int_nc01
	alias_attribute :response_time_in_seconds, :int_nc02
	alias_attribute :response_time_by_bhrs, :int_nc03
	alias_attribute :agent_resp_time_by_bhrs, :int_nc04
	alias_attribute :email_config_id, :long_nc01
	alias_attribute :subject, :string_nc01
	## We are naming it as quoted_text_flag since already a variable named quoted_text 
    ##is used by conversation_controller in case of reply inconversation
	alias_attribute :quoted_text_flag, :boolean_nc04
	alias_attribute :conversation_from_summary, :boolean_nc05
	# Using as import_id for segregating imported notes from actual notes
	alias_attribute :import_id, :long_nc02
	alias_attribute :additional_data, :text_nc02
	serialize :to_emails
	serialize :cc_emails
	serialize :bcc_emails
	serialize :text_nc01
	serialize :text_nc02, Hash # additional_data

	belongs_to_account	
	belongs_to :note, :class_name =>'Helpdesk::Note'
	belongs_to :email_config, foreign_key: "long_nc01"

	validate :cc_and_bcc_emails_count

	scope :default_select, -> {
		select("id, note_id, account_id, from_email, to_emails, cc_emails, bcc_emails, text_nc01, text_nc02, int_nc01, int_nc02, \
				int_nc03, int_nc04, long_nc01, long_nc02, string_nc01, boolean_nc04, boolean_nc05")
	}

	def self.resp_time_column
		:int_nc02
	end

	def self.resp_time_by_bhrs_column
		:int_nc03
	end

	def self.agent_resp_time_by_bhrs_column
		:int_nc04
	end

	def self.email_config_column
		:long_nc01
	end

  [:detected_lang, :translated_lang, :conv_store_id, :intent_response_info, :freddy_message_id].each do |config_type|
    define_method config_type do
      additional_data.dig(config_type)
    end

    define_method "#{config_type}=" do |value|
      additional_data[config_type] = value
    end
  end

	def cc_emails
		emails = read_attribute(:cc_emails)
		if (emails.is_a? Array) || (emails.is_a? String)
		  	emails
		else
		  	emails[:cc_emails] if emails.present?
		end    
	end

	def cc_emails=(emails)
		if emails.is_a? Array
		    emails = { :cc_emails => emails, :dropped_cc_emails => []}
		end
		write_attribute(:cc_emails, emails)
	end

	def cc_emails_hash
		emails = read_attribute(:cc_emails)
		if emails.is_a?(Array) || emails.is_a?(String)  || emails.blank?  
		  {cc_emails: emails, dropped_cc_emails: []}
		else
		  emails
		end
	end

	private

	def cc_and_bcc_emails_count
		if (!cc_emails.blank? && cc_emails.is_a?(Array) && cc_emails.count > TicketConstants.max_email_count) ||
				(!bcc_emails.blank? && bcc_emails.is_a?(Array) && bcc_emails.count > TicketConstants.max_email_count) ||
				(!to_emails.blank? && to_emails.is_a?(Array) && to_emails.count > TicketConstants.max_email_count)
			errors.add(:base, "You have exceeded the limit of #{TicketConstants.max_email_count} emails")
			return false
		end
		return true
	end

end
