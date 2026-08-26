class SpamWatcher::MailTracker
	include Itil::RedisKeys

	attr_accessor :identifier, :model, :email_attributes, :email_sub_attribute

	def initialize(args)
		self.identifier = args[:identifier]
		self.model = args[:model]
		self.email_attributes = args[:email_attributes] ? args[:email_attributes] : [:bcc_emails, :cc_emails, :to_emails]
		self.email_sub_attribute = args[:email_sub_attribute]
	end

	def register
		return if obvious?
		set_traces
		investigate
	end

	def suspicious?
		investigate if @suspicious.nil?
		@suspicious
	end

	def spammer?
		investigate if @spammer.nil?
		@spammer
	end

	def refresh
		$spam_watcher.del(sorted_set_key,occurrence_counter_key)
	end

	private

		def obvious?
			emails.count >= 10 && (@suspicious = @spammer = true) && Rails.logger.info("Blocking outgoing emails due to recipient count >= 10 for account #{Account.current.id}")
		end

		def sorted_set_key
			@sorted_set_key ||= SPAM_ACTIVITY_MONITOR_EMAIL_RECIPIENTS % {:id => self.identifier}
		end

		def occurrence_counter_key
			@occurrence_counter_key ||= SPAM_ACTIVITY_MONITOR_EMAIL_COUNT % {:id => self.identifier}
		end

		def set_traces
			set_expiry = !($spam_watcher.exists(sorted_set_key))
			$spam_watcher.pipelined do 
				$spam_watcher.sadd(sorted_set_key, emails)
				$spam_watcher.incr(occurrence_counter_key)
				if set_expiry
					$spam_watcher.expire(sorted_set_key, 48.hours.to_i)
					$spam_watcher.expire(occurrence_counter_key, 48.hours.to_i)
				end
			end
		end

		def get_traces
			$spam_watcher.pipelined do
				$spam_watcher.scard(sorted_set_key)
				$spam_watcher.get(occurrence_counter_key)
			end
		end

		def investigate
			recipient_count, email_occurrence = get_traces  
			@suspicious = @spammer = false
			if(recipient_count >= suspicious_recipient_count)
				@suspicious = true
				if(email_occurrence.to_i <= suspicious_occurrence_count)
					Rails.logger.info "Blocking outgoing emails due to recipient count-#{recipient_count}, threshold-#{suspicious_recipient_count} and email occurance count-#{email_occurrence}, threshold-#{suspicious_occurrence_count} for account #{Account.current&.id}"
					@spammer = true
				end
			end  
		end

		def emails
			if(self.email_sub_attribute)
				@emails ||= self.email_attributes.inject([]) { |result, email_attribute| result | self.model.send(email_attribute)[self.email_sub_attribute] }
			else
				@emails ||= self.email_attributes.inject([]) { |result, email_attribute| result | self.model.send(email_attribute) }
			end
		end

		def suspicious_recipient_count
			MemoizeUntil.hour(:spam_analyser_max_email) { ($spam_watcher.get(SPAM_ACTIVITY_MAX_EMAIL_RECIPIENTS_COUNT) || 40).to_i }
		end

		def suspicious_occurrence_count
			MemoizeUntil.hour(:spam_analyser_max_occurrence) { ($spam_watcher.get(SPAM_ACTIVITY_MAX_EMAIL_OCCURRENCE_COUNT) || 5).to_i }
		end

end