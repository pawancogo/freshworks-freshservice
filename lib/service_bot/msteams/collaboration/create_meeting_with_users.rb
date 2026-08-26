# frozen_string_literal: true
module ServiceBot
  module Msteams
    module Collaboration
      class CreateMeetingWithUsers
        def initialize(params)
          @account = Account.current
          @tool = params[:tool]
          @title = params[:title]
          @context = params[:context]
          @context_id = params[:context_id]
          @agent_ids = params[:agent_ids]
          @agent_emails = params[:agent_emails]
        end

        def call
          @response = ServiceBot::Actions::CreateMeeting.new(meeting_params).call
          return @response unless @response.status.eql?(200)
          return Faraday::Response.new(status: 500, body: { error: create_collab_meeting_entry.errors.full_messages } ) unless create_collab_meeting_entry.save
          send_meeting_notification if notification_users_list.present?
          @response.body[ServiceBot::Collaboration::Constants::RESPONSE_DATA][ServiceBot::Collaboration::Constants::RESPONSE_ITEM] =  meeting_details.merge({ failed: failed_users } )
          @response
        end

        private

        def meeting_params
          {
            tool: @tool,
            title: @title,
            invitee_emails: get_invitee_emails,
            act_as: 'user'
          }
        end

        def meeting_details
          Itil::CollabMeetingBlueprint.render_as_hash(context_item.meeting, view: :meeting_notification)
        end

        def context_item
          @_context_item ||= @account.safe_send(@context).find_by(display_id: @context_id)
        end

        def create_collab_meeting_entry
          @_collab_meeting_entry ||= Itil::CollabMeeting.new(context: context_item, user: User.current, channel: @tool, account_id: @account.id, subject: @title, link: meeting_url)
        end

        def send_meeting_notification
          SidekiqWorker.enqueue(ServiceBot::Msteams::CollabMeetingNotificationWorker, notification_params)
        end

        def notification_params
          {
            initiator: User.current.name,
            meeting_title: @title,
            meeting_url: meeting_url,
            users_list: notification_users_list
          }
        end

        def notification_users_list
          @_notification_users_list ||= get_invitee_emails - failed_users
        end

        def failed_users
          @_failed_users ||= @response.body.dig(ServiceBot::Collaboration::Constants::RESPONSE_DATA, ServiceBot::Collaboration::Constants::RESPONSE_ITEM, ServiceBot::Collaboration::Constants::RESPONSE_FAILED)
        end

        def meeting_url
          @_meeting_url ||= @response.body.dig(ServiceBot::Collaboration::Constants::RESPONSE_DATA, ServiceBot::Collaboration::Constants::RESPONSE_ITEM, ServiceBot::Collaboration::Constants::RESPONSE_JOINURL)
        end

        def get_invitee_emails
          @_emails ||= begin
            agents_emails = @agent_ids.present? ? Account.current.agents_from_cache.each_with_object([]) { |agent, result| result << agent.email if agent.user_id.in?(@agent_ids) } : []
            (@agent_emails + agents_emails).uniq
          end
        end
      end
    end
  end
end
