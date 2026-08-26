class Helpdesk::Note
	module Itil
		  extend ActiveSupport::Concern

    included do
		attr_accessor :disable_pagerduty
		after_commit :add_comment_to_yammer_feed, on: :create, :if => Proc.new { is_app_installed?(:yammer) }
		after_commit :push_notes_to_pagerduty, on: :create, :if => Proc.new { is_app_installed?(:pagerduty) }
	end
	def add_comment_to_yammer_feed
		return if self.incoming || self.private || self.notable.source != ::TicketConstants::SOURCE_KEYS_BY_NAME["yammer"]
		current_account = Account.current
		user_name = current_account.all_users.find_by(id: user_id).name
		#if account.user_credentials.get_app_token("yammer")
			#mapping_obj = Account.current.yammer_feeds.get_post_id(true,self.notable.id)
			#reply_id = mapping_obj.first.yammer_feed_id if mapping_obj
			SidekiqWorker.enqueue(::Integrations::YammerFeedWorker, { :account_id => current_account.id, :action => false,
				:body => user_name << " replied as " << self.body, :parent_id => self.notable.id, 
				:module => self.notable_type.demodulize.downcase.pluralize, :tree => true }) 
		#end
	end

	def push_notes_to_pagerduty
		SidekiqWorker.enqueue(::Integrations::PagerdutyWorker,{:event => "trigger_updates", :act_on_id => self.id, :act_on_class => self.class.name}) unless disable_pagerduty
	end

	private

	def human_note?	
		human_note_for_ticket? && !user.system_user?
	end

	def is_app_installed?(app)
		::Account.current.installed_app_data(app)
	end
	end
end
