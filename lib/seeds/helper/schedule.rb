# frozen_string_literal: true

module Seeds
  module Helper
    module Schedule
      DEFAULT_SCHEDULE_CONFIG = {
        on_date: '1',
        every: '1',
        hour: '12',
        min: '00',
        schedule_ends: '2',
        monthly_schedule_type: 'specific_day',
        one_time_schedule_date: ''
      }.freeze

      MSSQL_SCHEDULE_CONFIG = {
        name: 'MSSQL Server Disk Space Checking',
        subject: 'Please Check MSSQL Server Disk Space',
        ticket_type: 'Incident',
        description_html: '<p dir="ltr" style="color: rgb(34, 34, 34); font-family: arial, sans-serif;"><span style="font-size: 15px; font-family: Arial; color: rgb(0, 0, 0); background-color: transparent;">Please check MSSQL Server Disk space and report to Database team if the the disk space exceeds 80%</span></p><p><br style="color: rgb(34, 34, 34); font-family: arial, sans-serif; font-size: 13.333333969116211px;"><span style="font-size: 15px; font-family: Arial; color: rgb(0, 0, 0); background-color: transparent;"></span></p>'
      }.freeze

      def seed_workspace_schedules(workspace_ids = [])
        return unless should_seed_workspace?(workspace_ids)

        workspace_ids.each do |workspace_id|
          create_mssql_schedule(workspace_id)
        end
      end

      private

      def account
        ::Account.current
      end

      def workspace
        ::Workspace.current
      end

      # Cache system_user to avoid repeated database queries
      def system_user
        account.system_user_from_cache
      end

      def default_schedule_data
        time_zone = get_time_zone
        user_time = Time.zone.now.in_time_zone(time_zone)
        start_date = user_time.strftime(account.date_type(:short_day_separated))

        DEFAULT_SCHEDULE_CONFIG.merge(start_date: start_date)
      end

      def default_handler_data(subject:, ticket_type:, extra_fields: {})
        base_ticket_data = {
          email: Helpdesk::EMAIL[:default_requester_email],
          requester_id: '',
          subject: subject,
          ticket_type: ticket_type,
          status: ::Ticket::TicketField::TicketStatus::OPEN,
          priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
        }

        {
          helpdesk_ticket: base_ticket_data.merge(extra_fields),
          cc_emails: ''
        }
      end

      def get_time_zone
        system_user.time_zone || account.time_zone
      end

      def should_seed_workspace?(workspace_ids)
        return false unless workspace_ids.include?(workspace.try(:display_id))

        !Itil::Schedule.exists?(account_id: account.id, workspace_id: workspace.try(:display_id), name: MSSQL_SCHEDULE_CONFIG[:name])
      end

      def create_mssql_schedule(workspace_id)
        Itil::Schedule.seed(:account_id, :workspace_id, :name) do |schedule|
          schedule.account_id = account.id
          schedule.workspace_id = workspace_id
          schedule.name = MSSQL_SCHEDULE_CONFIG[:name]
          schedule.status = Itil::ScheduleConstants::STATUS_KEYS_BY_TOKEN[:on_hold]
          schedule.frequency = Itil::ScheduleConstants::FREQUENCY_KEYS_BY_TOKEN[:monthly]
          schedule.user = system_user
          schedule.period_attributes = { schedule_data: default_schedule_data }
          schedule.handler_attributes = build_handler_attributes
        end
      rescue StandardError => e
        Rails.logger.error("Failed to create MSSQL schedule: #{e.message}")
        raise
      end

      def build_handler_attributes
        {
          handler_data: default_handler_data(
            subject: MSSQL_SCHEDULE_CONFIG[:subject],
            ticket_type: MSSQL_SCHEDULE_CONFIG[:ticket_type],
            extra_fields: build_extra_fields
          ),
          description_html: MSSQL_SCHEDULE_CONFIG[:description_html]
        }
      end

      def build_extra_fields
        {
          source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal],
          group_id: '',
          responder_id: '',
          department_id: ''
        }
      end
    end
  end
end
