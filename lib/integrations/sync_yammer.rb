require 'yammer'
class Integrations::SyncYammer 
 
	attr_accessor :current_account,:yamr
	FUNCTION_TYPES = {:topic => 'messages_about_topic' , :inbox => 'messages_received'}
	
	def initialize(args={})
		@current_account = Account.current || Account.fetch_by_id(args[:account_id])
		yammer_app = current_account.installed_app_data(:yammer)
		if yammer_app
			access_token = yammer_app.user_credentials.first.auth_info["access_token"]
			#tag_id = yammer_app.configs[:inputs]['tag_id']
			#sync_tag = yammer_app.configs[:inputs]['sync_tags']
			@yamr = Yammer::Client.new(:access_token  => access_token)
			if args[:action]
				fetch_yammer_posts yammer_app #tag_id,sync_tag
			else
				post_yammer_comment args
			end
		end
	end

	private

	def last_sync_id type,id=nil
		#if id is nil it 
		yammer_app = current_account.installed_app_data(:yammer)
		unless yammer_app.blank?
			user_data = yammer_app.user_credentials.first
			key = ((type == "inbox".freeze) ? 'last_sync_m_id'.freeze : 'last_sync_t_id'.freeze)
			if id
				user_data.auth_info[key]	= id 
				user_data.save!			
			else
				last_sync_id = user_data.auth_info[key]
			end
		end
	end

  	def fetch_yammer_posts yammer_app #tag_list,sync_tag
  		#tags = tag_list.split(',')
  		# sync_id = last_sync_id
  		#fetch by admin tags
		process_response(get_response_from_yammer('inbox',last_sync_id('inbox')),'inbox',yammer_app)
  		#enable it on fetch using tag id karthickbabu
  		# 		if sync_tag.to_i == 1 
	 	#  		tags.each do |tag_id|
		# 		process_response(get_response_from_yammer('topic',last_sync_id(nil,'topic'),tag_list),'topic')
		# 	#end
		# end
	end

	def process_response response,type,yammer_app
		begin
			unless response.body.is_a?(String)
				if response.body[:messages][0]
					created_at = response.body[:messages][0][:created_at]
					sync_msg_id = response.body[:messages][0][:id]
					response.body[:messages].each_with_index do |message,index|
						next if index == 0
						if created_at < message[:created_at]
							created_at = message[:created_at]
							sync_msg_id = message[:id]
						end
					end
					last_sync_id type,sync_msg_id
					response.body[:messages].reverse_each do |message|
						process_message_obj message
				    end
				end
			else
				return unless response.body == "Authentication failure.".freeze
				yammer_app.destroy
				SubscriptionNotifier.send_with_sidekiq(:send_yammer_auth_failure, current_account)
				#send mail to admin and disable yammer integration
			end
		rescue => e
			NewRelic::Agent.notice_error(e, {:response_data => response.body})
		end
	end

	def get_response_from_yammer type,sync_id,f_params=nil
		params = []
		params << f_params if f_params
		params << {:newer_than => sync_id} if sync_id
		yamr.send(FUNCTION_TYPES[type.to_sym],*params)
		#type ? (sync_id ? (yamr.messages_received({:newer_than => sync_id})) : (yamr.messages_received)) : (sync_id ? (yamr.messages_about_topic(tag_id,{:newer_than => sync_id})) : (yamr.messages_about_topic(tag_id)))
	end

	def process_message_obj message
		user_id = message[:sender_id]
			pattern = /\[\[\w+:[0-9]+\]\]/
			yammer_user_obj = yamr.get_user(user_id)
			user_email,yammer_feed_id = yammer_user_obj.body[:contact][:email_addresses][0][:address],message[:id]
			message_body = message[:body][:parsed].gsub(pattern,"")
			return false if check_for_mapping?(yammer_feed_id)
			if message[:replied_to_id].nil?
				ticket_id = create_ticket_for_feed user_email,message_body
				create_yammer_feed_mapping yammer_feed_id,ticket_id,true,"tickets".freeze
				return ticket_id
			else
				map_obj = check_for_mapping?(message[:replied_to_id]) || process_dead_lock(message[:replied_to_id])
				#ticket_id = map_obj ?  : process_dead_lock message[:replied_to_id]
				if map_obj.local_integratable_type == "Helpdesk::Ticket"
					ticket_id = map_obj.local_integratable_id
					create_note_for_feed ticket_id, message_body,user_email 
					create_yammer_feed_mapping yammer_feed_id,ticket_id,false,"tickets".freeze
					return ticket_id
				else
					#process_message_obj yamr.get_message(message[:replied_to_id]).body
					post_id = map_obj.local_integratable_id
					create_post_for_feed post_id, message_body,user_email 
					create_yammer_feed_mapping yammer_feed_id,post_id,false,"posts".freeze
					return post_id
				end
			end
	end

	def process_dead_lock reply_id
		ticket_id = process_message_obj(yamr.get_message(reply_id).body)
		check_for_mapping? reply_id
	end

	def check_for_mapping? feed_id
		current_account.yammer_feeds.find_by(yammer_feed_id: feed_id)
	end

	def create_ticket_for_feed user_email,message
		ticket_obj = current_account.tickets.new(:source => TicketConstants::SOURCE_KEYS_BY_NAME["yammer"],
										:subject => truncate_subject(message,100) ,
										:email => user_email, 
										:ticket_body_attributes => {:description => message,:description_html => message})
		ticket_obj.save_ticket!
		ticket_obj.id
	end

	def create_note_for_feed ticket_id,body,user_email
		note_obj = current_account.tickets.find_by(id: ticket_id).notes.new(note_body_attributes: {body: body, body_html: body}, source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["note"], user_id: fetch_user_id(user_email), incoming: true, private: false )
		note_obj.save_note!
	end

	def create_post_for_feed post_id,body,user_email
		post_obj = current_account.posts.find_by(id: post_id).topic.posts.new(user_id: fetch_user_id(user_email), body: body, body_html: '<p>' + body + '</p>', native: false)
		post_obj.save
	end

	def truncate_subject(subject , count)	
		puts "truncate subject #{subject}"
		(subject.length > count) ? "#{subject[0..(count - 1)]}..." : subject
  	end

	def fetch_user_id(user_email)
		user_obj = current_account.all_users.with_conditions("email='#{user_email}'")
		if user_obj.blank?
			user_params = { name: user_email.split('@')[0], email: user_email }
			user = UserCreateService.new({ user_params: user_params }).call
			user ? user.id : nil
		else
			user_obj.first.id
		end
	end

	def create_yammer_feed_mapping yammer_feed_id,param_id,action_value,type
		current_account.send(type).find_by(id: param_id).yammer_feed.create(yammer_feed_id: yammer_feed_id, parent: action_value)
	end

	def post_yammer_comment args
		if args[:tree]
			mapping_obj = current_account.yammer_feeds.get_post_id(true,args[:parent_id],'Helpdesk::Ticket')
			if mapping_obj
				reply_id = mapping_obj.first.yammer_feed_id
				resp_id = create_yammer_post args[:body],reply_id
				create_yammer_feed_mapping resp_id,args[:parent_id],false,args[:module]
			end
		else
			if args[:parent_body].present?
				resp_id = create_yammer_post args[:parent_body]+args[:body]
				create_yammer_feed_mapping resp_id,args[:parent_id],true,args[:module]
			else
				reply_id = current_account.yammer_feeds.get_post_id(true,args[:topic_id],'Post').last.yammer_feed_id
				resp_id = create_yammer_post args[:body],reply_id
				create_yammer_feed_mapping resp_id,args[:parent_id],false,args[:module]
			end
			
		end
	end


	def create_yammer_post body,reply_id=nil
		begin
			resp = reply_id ? yamr.create_message(body,:replied_to_id => reply_id) : yamr.create_message(body)
			resp.body[:messages][0][:id]
		rescue => e
			NewRelic::Agent.notice_error(e)
		end
	end
end