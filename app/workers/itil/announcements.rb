module Itil::Announcements
  class FetchAnnouncements < BaseWorker
    sidekiq_options queue: :activate_announcements

    def perform(args)
      Sharding.run_on_all_replicas do
        Itil::Announcement.includes(:account).where(["planned_start_date > ? AND planned_start_date <= ?",
          Time.now.utc, (Time.now.utc + 1.week)]).find_each(batch_size: 500) do |announcement| 
            announcement.account.make_current
            announcement.remove_job
            announcement.enqueue_job
        ensure
          Account.reset_current_account
        end
      end
    end
  end

  class PostToYammer < BaseWorker
    sidekiq_options queue: :activate_announcements

    def perform(args)
      announcement = Account.current.itil_announcements.exclude_archived_ws.find(args[:announcement_id])
      return unless announcement
      announcement.first_post.post_to_yammer
    end
  end

  class ClearPortalCache < BaseWorker
    sidekiq_options queue: :activate_announcements

    def perform(args)
      Account.current.portals.each { |portal|
        [Rails.application.routes.url_helpers.support_home_path, 
          Rails.application.routes.url_helpers.support_announcements_path].each { |uri|
          # similar to cache_path generated in support_controller. 
          key = Digest::SHA2.hexdigest("#{portal.cache_prefix}#{uri}")
          MemcacheKeys.delete_from_cache("views/#{key}")
        }
      }
    end
  end

  class SendAnnouncementEmail < BaseWorker
    sidekiq_options queue: :activate_announcements

    def perform(args)
      @announcement = Account.current.itil_announcements.exclude_archived_ws.find(args[:announcement_id])
      return unless @announcement
      Sharding.run_on_replica do
        if @announcement.send_email
          visibility = Itil::Announcement::VISIBILITY_BY_KEY[@announcement.visibility]
          case visibility
            when :agents_only
              send_generic_emails(:technicians)
            when :everyone
              if Account.current.msp_enabled?
                send_generic_emails(:technicians)
                send_emails_to_requesters_with_department_url
              else
                send_generic_emails(:users)
              end
            when :grouped_visibility
              if Account.current.msp_enabled?
                send_generic_emails(:technicians)
                send_emails_to_groups_and_departments_with_department_url
              else
                send_emails_to_agents_and_req_groups_and_departments
              end
            end
        end
        send_email_with_params(@announcement.cc_list.strip) if @announcement.cc_list.present?
      end
    end

    def send_generic_emails(user_type)
      users = (user_type == :technicians) ? unblocked_active_users.technicians : unblocked_active_users
      users.find_in_batches(batch_size: 30) do |recipients|
           send_email_with_params(recipients.map(&:email))
      end
    end

    def send_emails_to_agents_and_req_groups_and_departments
      users = Account.current.technicians.ids
      req_ids, dept_ids = fetch_group_ids_and_dept_ids
      users.concat(Itil::RequesterGroupMapping.where(group_id: req_ids).pluck(:requester_id)) if req_ids.present?
      users.concat(Itil::DepartmentUser.where(department_id: dept_ids).pluck(:user_id)) if dept_ids.present?
      users.uniq!
      unblocked_active_users.where(id: users).find_in_batches(batch_size: 30) do |recipients|
        send_email_with_params(recipients.map(&:email))
      end
    end

    def send_emails_to_requesters_with_department_url
      mail_sent_users = []
      department_to_portal_url = Account.current.portals.where.not(portal_url: nil).where.not(department_id: nil).pluck(:department_id, :portal_url).to_h

      department_to_portal_url.keys.each do |department_id|
        unblocked_active_users.joins(:department_users)
          .where("itil_department_users.department_id = ? AND helpdesk_agent = 0", department_id)
          .find_in_batches(batch_size: 50) do |recipients|
              recipients = recipients - mail_sent_users
              mail_sent_users.concat(recipients)
              send_email_with_params(recipients.map(&:email), department_to_portal_url[department_id])
        end
      end
      send_emails_to_requesters_not_in(mail_sent_users.map(&:id))
    end

    def send_emails_to_requesters_not_in(not_in_ids)
      unblocked_active_users.where.not(id: not_in_ids).where(helpdesk_agent: false)
        .find_in_batches(batch_size: 30) do |recipients|
           send_email_with_params(recipients.map(&:email))
        end
    end

    def send_emails_to_groups_and_departments_with_department_url
      req_ids, dept_ids = fetch_group_ids_and_dept_ids
      user_ids_from_req_gps = Itil::RequesterGroupMapping.where(group_id: req_ids).pluck(:requester_id) if req_ids.present?
      dept_users = Itil::DepartmentUser.where("department_id in (?) or user_id in (?)", dept_ids, user_ids_from_req_gps)
                                 .pluck(:user_id, :department_id)
      dept_to_portal_url = Account.current.portals.where.not(department_id: nil).where.not(portal_url: nil).pluck(:department_id, :portal_url).to_h
      dept_with_portal_url_to_users = process_dept_with_portal_url_to_users(user_ids_from_req_gps, dept_to_portal_url, dept_users)
      dept_with_portal_url_to_users.keys.each do |department_id|
        unblocked_active_users.where(id: dept_with_portal_url_to_users[department_id], helpdesk_agent: false)
                                                                  .find_in_batches(batch_size: 30) do |recipients|
          send_email_with_params(recipients.map(&:email), dept_to_portal_url[department_id])
        end
      end
    end

    def process_dept_with_portal_url_to_users(user_ids_from_req_gps, dept_to_portal_url, dept_users)
      dept_user_ids = dept_users.map { |user_id, _| user_id }
      main_portal_url_users = user_ids_from_req_gps.present? ? (user_ids_from_req_gps - dept_user_ids) : []
      analysed_user_ids = []
      dept_with_portal_url_to_users = dept_users.each_with_object({}) do |(user_id, department_id), result|
        if dept_to_portal_url.key?(department_id) && analysed_user_ids.exclude?(user_id)
          result[department_id] ||= []
          result[department_id] << user_id
          analysed_user_ids << user_id
        end
      end
      main_portal_url_users.push(*(dept_user_ids - analysed_user_ids))
      dept_with_portal_url_to_users[nil], dept_to_portal_url[nil] = main_portal_url_users, Account.current.host
      dept_with_portal_url_to_users
    end

    def send_email_with_params(recipients, department_portal_url = nil)
      options = {}
      options[:recipients] = recipients
      options[:department_portal_url] = department_portal_url if department_portal_url

      Itil::Notifier.send_with_sidekiq(:announcement_activation_mail, @announcement, options)
    end

    def unblocked_active_users
      unblocked_active_users_condition = Account.current.users.where("active = 1 AND blocked = 0 and email IS NOT NULL")
      unblocked_active_users_condition.select("users.id, users.email")
    end

    def fetch_group_ids_and_dept_ids
      accessibles = Sharding.run_on_primary do
        Itil::ItemAccessMapping.accessibles_by_type(@announcement)
      end
      [accessibles[:requester_group].map(&:accessible_id), accessibles[:itil_department].map(&:accessible_id)]
    end
  end

end