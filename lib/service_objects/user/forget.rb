module ServiceObjects::User
	class Forget
		attr_accessor :object, :options
		
		# obj - user object
		# _opt - agent forget case might come with extra options
		def initialize(obj, _opt=nil)
			@object = obj
			@options = _opt
			@ocs_in_sync = @object.ocs_in_sync?
		end

		def forget
			delete_appcues_data if Rails.env.production?
			mark_as_forgotten
			mark_as_deleted
			mask_pii
			SidekiqWorker.enqueue(NullifyLookupFields, {user_id: object.id}) # When a user is forgotten, we should ideally remove its entries in fields with user datasource, Against GDPR norms.
			if object.save
				delete_pii_associations
				log_gdpr_actions
				schedule_clear
				remove_from_oncall
				return true
			end
			false
		end

		def hard_forget!
			delete_requester_associations
			delete_requested_for_tickets
      delete_ams_data if Ams.account_config.present?
			object.destroy unless agent? || has_made_system_changes?
		end

		def handle_sb_forget_callbacks
			log_gdpr_actions
			schedule_clear
		end

		private

			def mark_as_forgotten
			    object.remove_configuration
				object.forgotten = true
				object.api_name = nil
				# clear all set preferences
				object.preferences = { 
					privacy: {
						forgotten_at: Time.now.to_i,
						actor: (User.current && User.current.id)
					},
					was_agent: agent? ? true : false
				}
			end

			def mark_as_deleted
				object.deleted = true
				# object.deleted_at = Time.zone.now - marks the user as spam
			end

			def mask_pii
				object.set_external_id
				object.first_name = "Forgotten User"
				object.last_name = nil
				object.email = nil
				object.location_id = nil
				object.last_login_ip = object.current_login_ip = nil
				object.phone = object.mobile = nil
				object.address = nil
				object.job_title = nil
				object.description = nil
				object.single_access_token = nil # being reset from authlogic - unique index on column
				object.custom_field_aliases.each { |field_alias|
					object.send("#{field_alias}=", nil)
				}
				object.vip_user = false
			end

			def delete_pii_associations
				object.avatar.try(:destroy)
				object.ad_user.try(:destroy)
				SidekiqWorker.enqueue(Integrations::DestroyGoogleContacts, { user_id: object.id })
				object.user_credentials.map(&:destroy)
				object.user_emails.map(&:destroy)
				object.tag_uses.map(&:destroy)
			end

			def log_gdpr_actions
				object.generate_activities_for_privacy(:forget, agent?)
				object.publish_audit_for_privacy(agent?) if agent?
			end

			def delete_requester_associations
				object.tickets.find_each(batch_size: 100) { |ticket|
					ticket.destroy
				}
				object.notes.find_each(batch_size: 100) { |note|
					note.destroy
				}
				object.archived_tickets.find_each(batch_size: 100) do |archived_ticket|
					Helpdesk::Archived::Ticket.load_archived_associations(archived_ticket.display_id, archived_ticket).destroy
				end
			end
            # delete the ticket's for which the user is an requester for also
			def delete_requested_for_tickets
               object.account.itil_tickets.where(requested_for: object.id).includes(:ticket).find_each(batch_size: 100) { |itil_ticket| 
               	itil_ticket.ticket.destroy	
               }
			end

			def has_made_system_changes?
				return true if Itil::Approval.where(member_id: object.id).exists?
				[Itil::Change, Itil::Problem, Itil::Release].each do |module_name|
					return true if module_name.where(requester_id: object.id).exists?
				end
				# no need to check replied_by since we're checking posts below
				return true if Itil::Announcement.where(user_id: object.id).exists?
				return true if Post.where(user_id: object.id).exists?
				return true if Solution::Article.where("user_id = ? OR modified_by = ?", object.id, object.id).exists?
				false
			end

			def schedule_clear
				opt = { user_id: object.id }
				opt.merge!(options: options) if options
				# added the below explicit value assignment to avoid ignorance due to nil value from kairos
				is_agent = agent? ? true : false
				args = {method: "enque_job".freeze, id: object.id, scheduled_time: (Time.zone.now + (Time.zone.today.sunday - Time.zone.today).to_i.day.to_i).iso8601, partition: KairosWrapper::HIGH_RPM, webhook_params: {account_id: Account.current.id, user_id:object.id, agent: is_agent, to_invoke: 'forget_user'}}
				SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
			end

			def agent?
				# since agent will be converted to requester during this process
				options && options[:agent]
			end

			def delete_ams_data
				Ams::ForgetUser.enqueue(object.id)
			end

			def delete_appcues_data
				return if Account.current.analytics_disabled? || object.analytics_disabled?
				GlobalSidekiqWorker.enqueue(Account::AppcuesUserDeleteWorker, { account_id: Account.current.id, user_id: object.id })
			end

			def remove_from_oncall
				return unless @ocs_in_sync
				SidekiqWorker.enqueue(Ticket::TicketRespondersDestroyWorker, { object_id: @object.id, object_name: @object.name, object_type: :user })
				Ocs::Worker::ForgetUser.enqueue({ product_user_id: @object.id })
			end
	end
end
