# frozen_string_literal: true
module Software
  module SaasDiscoverySpecHelper
    SYNC_STATUSES = (Software::SaasDiscoveryConstants::STATUS_MAPPING.map { |_key, value| value } - [Software::SaasDiscoveryConstants::STATUS_MAPPING[:not_available]]).freeze
    ERROR_REPORT_STATUS = %w( NOT_STARTED SUCCESS TRIGGERED IN_PROGRESS FAILED NOT_AVAILABLE ).freeze
    # One FO app id per integration display name (avoids e.g. dropbox + dropbox_business Collapsing meta.integrations)
    FO_APP_IDS_UNIQUE_BY_DISPLAY_NAME = Software::SaasDiscoveryConstants::SAAS_APP_CONFIG
      .group_by { |entry| entry[1] }
      .values
      .map { |entries| entries.first[0] }
      .freeze

    def create_sync_statuses(count = 1, args = {}) # pattern from FO endpoint
      statuses = {
        meta: create_meta(args),
        result: {
          data: [],
          status_count: {},
          integrations: []
        }
      }
      integration_sequence = sync_status_integration_sequence(count, args)
      count.times do |index|
        row_args = integration_sequence ? args.merge(integration: integration_sequence[index]) : args
        statuses[:result][:data] << sync_status(row_args)
      end
      statuses[:result][:integrations] = statuses[:result][:data].map { |status| status[:integration] }.uniq
      statuses[:result][:status_count] = calculate_status_count(statuses)
      statuses
    end

    def create_sync_status(args = {}) # this is for sync_now response.
      {
        meta: create_meta(args),
        result: {
          data: sync_status(args)
        }
      }
    end

    def create_sync_overviews(count = 1, args = {}) # pattern for FO overview endpoint
      sync_overview = {
        meta: create_meta(args),
        result: {
          status_count: {},
          data: {
            in_progress: [],
            incomplete: [],
            failed: []
          }
        }
      }
      if count > 0
        sync_overview[:result][:status_count] = {
          in_progress: rand(1..200),
          incomplete: rand(1..200),
          failed: rand(1..200)
        }
        sync_overview[:result][:data][:in_progress] = create_overviews(:in_progress, count)
        sync_overview[:result][:data][:incomplete] = create_overviews(:incomplete, count)
        sync_overview[:result][:data][:failed] = create_overviews(:failed, count)
      end
      sync_overview
    end

    def sync_statuses_pattern(statuses = {}) # FS response pattern
      sync_statuses = {
        sync_statuses: [],
        meta: {
          integrations: [],
          status_count: {}
        }
      }
      if statuses.present?
        sync_statuses[:meta] = statuses[:meta]
        mapped_integrations = statuses[:result][:integrations].map { |integration| { id: integration.downcase, display_name: Software::SaasDiscoveryConstants::FO_APP_ID_VS_APP_NAME[integration.downcase]} }
        sync_statuses[:meta][:integrations] = mapped_integrations.uniq { |integration| integration[:display_name] }
        sync_statuses[:meta][:status_count] = statuses[:result][:status_count]
        statuses[:result][:data].each do |status|
          sync_statuses[:sync_statuses] << parse_sync_status(status)
        end
      end
      sync_statuses
    end

    def sync_status_pattern(status = {}) # FS response pattern for sync_now
      sync_status = {
        sync_status: [],
        meta: {}
      }
      if status.present?
        sync_status[:sync_status] = parse_sync_status(status[:result][:data])
        sync_status[:meta] = status[:meta]
      end
      sync_status
    end

    def overview_pattern(overview = {}) # FS response pattern for overview
      response = {
        overview: parse_overview(overview),
        meta: {}
      }
      response[:meta] = overview[:meta]
      response[:meta][:status_count] = overview[:result][:status_count]
      response
    end

    def create_software_statuses(count = 1, args = {})
      statuses = {
        meta: create_meta(args),
        result:  {
          data: []
        }
      }
      count.times do
        statuses[:result][:data] << create_software_status(args)
      end
      statuses
    end

    def software_status_pattern(software_status = {}) # FS response pattern for software-status
      response = {
        application_sync_statuses: [],
        meta: software_status[:meta]
      }
      software_status[:result][:data].each do |status|
        response[:application_sync_statuses] << parse_software_status(status)
      end
      response
    end

    def software_status_show_pattern(software_status = {})
      {
        application_sync_status: parse_software_status(software_status[:result][:data][0]),
        meta: software_status[:meta]
      }
    end

    private

    def sync_status_integration_sequence(count, args)
      return nil if args[:integration].present?

      if count > 1
        FO_APP_IDS_UNIQUE_BY_DISPLAY_NAME.shuffle.take(count)
      else
        nil
      end
    end

    def create_meta(args = {})
      {
        'exit-code': 0 || args[:'exit-code'],
        message: Faker::Lorem.characters(number: 50),
        route_id: 'get.saas.syncstatuses',
        user_message: 'User message not set for key: user_messages.get.saas.syncstatuses.0'
      }
    end

    def parse_sync_status(status)
      status[:current_step] = get_current_step(status)
      status[:error_report_available] = get_error_report_available(status)
      status[:image_url] = Software::SaasDiscoveryConstants::SAAS_APP_LOGO_URLS[status[:integration].downcase]
      status[:integration_id] = status[:integration].downcase
      status[:integration_display_name] = Software::SaasDiscoveryConstants::FO_APP_ID_VS_APP_NAME[status[:integration].downcase]
      status.delete(:error_csv_path)
      status.delete(:integration)
      status
    end

    def sync_status(args = {})
      status = {
        integration: args[:integration] || Software::SaasDiscoveryConstants::FO_APP_IDS.sample,
        image_url: args[:image_url] || Faker::Internet.url,
        config_id: SecureRandom.uuid,
        config_name: Faker::Lorem.characters(number: 50),
        error_csv_path: Faker::Internet.url,
        last_sync_time: Faker::Time.between(from: Time.zone.now, to: Time.zone.now).to_s,
        next_scheduled_time: Faker::Time.between(from: Time.zone.now, to: Time.zone.now + 1).to_s,
        error_message: Faker::Lorem.characters(number: 100),
        total_app_count: Faker::Number.number(digits: 2),
        success_app_count: Faker::Number.number(digits: 2),
        usage_sync_period: Faker::Number.number(digits: 3)
      }
      load_status(status, args)
      status
    end

    def load_status(status, args)
      status[:credential_verification] = args[:cerdential_verification_status] || SYNC_STATUSES.sample
      status[:app_sync_status] = args[:app_sync_status] || SYNC_STATUSES.sample
      status[:app_user_sync_status] = args[:app_user_sync_status] || SYNC_STATUSES.sample
      status[:app_user_usage_sync_status] = args[:app_user_usage_sync_status] || SYNC_STATUSES.sample
      status[:overall_status] = args[:overall_status] || SYNC_STATUSES.sample
      status[:error_report_status] = ERROR_REPORT_STATUS.sample
    end

    def create_overviews(status, count)
      overviews = []
      count.times do
        overview = {
          integration: Software::SaasDiscoveryConstants::FO_APP_IDS.sample.upcase,
          config_id: SecureRandom.uuid,
          overall_status: Software::SaasDiscoveryConstants::STATUS_MAPPING[status]
        }
        overviews << overview
      end
      overviews
    end

    def create_software_status(args)
      {
        application_id: Faker::Number.number(digits: 5),
        app_user_sync_status: args[:app_user_sync_status] || SYNC_STATUSES.sample,
        app_user_usage_sync_status: args[:app_user_usage_sync_status] || SYNC_STATUSES.sample,
        total_user_count: Faker::Number.number(digits: 2),
        success_user_count: Faker::Number.number(digits: 2),
        overall_status: args[:overall_status] || SYNC_STATUSES.sample,
        config_id: SecureRandom.uuid,
        integration: Software::SaasDiscoveryConstants::FO_APP_IDS.sample
      }
    end

    def parse_software_status(status = {})
      {
        application_id: status[:application_id],
        app_user_sync_status: status[:app_user_sync_status],
        app_user_usage_sync_status: status[:app_user_usage_sync_status],
        total_user_count: status[:total_user_count],
        success_user_count: status[:success_user_count],
        overall_status: status[:overall_status],
        has_sync_status: status[:has_sync_status] || false,
        config_id: status[:config_id],
        integration_id: status[:integration]&.downcase
      }
    end

    def parse_overview(overviews)
      response = []
      [Software::SaasDiscoveryConstants::STATUS_MAPPING[:in_progress].downcase, Software::SaasDiscoveryConstants::STATUS_MAPPING[:incomplete].downcase, Software::SaasDiscoveryConstants::STATUS_MAPPING[:failed].downcase].each do |status_group|
        overviews[:result][:data][status_group.to_sym].each do |overview|
          response << process_overview(overview)
        end
      end
      response
    end

    def process_overview(overview)
      overview[:integration_id] = overview[:integration].downcase
      overview[:integration_display_name] = Software::SaasDiscoveryConstants::FO_APP_ID_VS_APP_NAME[overview[:integration].downcase]
      overview[:image_url] = Software::SaasDiscoveryConstants::SAAS_APP_LOGO_URLS[overview[:integration].downcase]
      overview.delete(:integration)
      overview
    end

    def get_current_step(status)
      current_step = Software::SaasDiscoveryConstants::CONFIG_STEPS[0].to_s
      Software::SaasDiscoveryConstants::CONFIG_STEPS.each do |step|
        current_step = step.to_s if Software::SaasDiscoveryConstants::STATUS_PARAMS.include? status[step]
      end
      current_step
    end

    def calculate_status_count(statuses)
      status_count = {
        success: 0,
        in_progress: 0,
        incomplete: 0,
        failed: 0
      }
      statuses[:result][:data].each do |status|
        case status[:overall_status]
        when Software::SaasDiscoveryConstants::STATUS_MAPPING[:success]
          status_count[:success] += 1
        when Software::SaasDiscoveryConstants::STATUS_MAPPING[:in_progress]
          status_count[:in_progress] += 1
        when Software::SaasDiscoveryConstants::STATUS_MAPPING[:incomplete]
          status_count[:incomplete] += 1
        when Software::SaasDiscoveryConstants::STATUS_MAPPING[:failed]
          status_count[:failed] += 1
        end
      end
      status_count
    end

    def get_error_report_available(status)
      status[:error_report_status].present? && !credential_verification_failed?(status) && (valid_error_report_state?(status) || error_report_unavailable?(status))
    end

    def credential_verification_failed?(status)
      status[:credential_verification] == Software::SaasDiscoveryConstants::STATUS_MAPPING[:failed]
    end

    def error_report_unavailable?(status)
      (status[:overall_status] == Software::SaasDiscoveryConstants::STATUS_MAPPING[:incomplete] && status[:error_report_status] == Software::SaasDiscoveryConstants::STATUS_MAPPING[:not_available])
    end

    def valid_error_report_state?(status)
      [Software::SaasDiscoveryConstants::STATUS_MAPPING[:success], Software::SaasDiscoveryConstants::STATUS_MAPPING[:failed], Software::SaasDiscoveryConstants::STATUS_MAPPING[:in_progress]].include?(status[:error_report_status])
    end
  end
end
