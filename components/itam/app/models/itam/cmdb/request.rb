# frozen_string_literal: true

module Itam
  module Cmdb
    class Request < ApplicationRecord
      default_scope -> { where('item_type NOT IN (?)', ARCHIVED_ITEM_TYPE.values) }
      attr_accessor :item_category, :item_name, :item_user_id, :item_user_name, :item_department_id, :item_department_name, :item_location_id, :item_location_name, :item_agent_id, :item_agent_name, :item_group_id, :item_group_name, :item_impact, :software_type

      include ::UtilityConcerns::CentralService
      include Itil::SaveModelChanges
      include Workspace::NonArchivedScope
      include Va::Observer::ItilObserverUtil
      include Va::Observer::CommonWorkflowUtil

      self.table_name = 'device42_cmdb_requests'
      self.primary_key = :id
      attr_accessor :system_operation # this is set to true for any system performed operations like cmdb_request destroy during CI replacement in loaner SR. This is later used to change the actor to system in central payload. Check the usage in cmdb_request.
      attr_accessor :reanalyse_impacts, :system_operation

      ITEM_TYPE = {
        assets: 1,
        business_services: 2,
        devices: 3,
        resources: 4
      }.freeze

      SOFTWARE_TYPE = 101
      # SQL condition for finding reserved devices in a date range. Bind order: device_ids, from_date, to_date.
      RESERVED_DEVICES_WHERE_CONDITION = "requestable_type = 'Catalog::RequestedItem' and item_id in (?) and item_type = #{ITEM_TYPE[:devices]} and from_date < ? and to_date > ?".freeze
      ITEM_TYPE_WITH_SOFTWARE = ITEM_TYPE.merge(softwares: SOFTWARE_TYPE).freeze
      ARCHIVED_ITEM_TYPE = {
        archived_devices: 51,
        archived_resources: 52
      }.freeze


      ITEM_TYPE_BY_ID = ITEM_TYPE.invert.freeze
      ITEM_TYPE_BY_ID_WITH_SOFTWARE = ITEM_TYPE_WITH_SOFTWARE.invert.freeze

      ADDED_BY = {
        user: 0,
        impacted_service_analyser: 1,
        alert_management: 2
      }.freeze

      ITEM_TYPE_TO_ATTRIBUTE = ITEM_TYPE_BY_ID.transform_values { |val| "related_#{val.to_s.singularize}_id".to_sym }.freeze

      ADDED_BY.each do |actor, actor_code|
        define_method("added_by_#{actor}?") do
          added_by == actor_code
        end
      end

      ITEM_TYPE_TO_CUSTOM_MODEL_CHANGE_WORKFLOW_KEY = {
        assets: :associated_d42_asset_added,
        devices: :associated_d42_device_added,
        resources: :associated_d42_resource_added,
        business_services: :associated_d42_business_service_added
      }
      IMPACTED_BUSINESS_SERVICE_WORKFLOW_KEY = :impacted_d42_business_service_added

      SUPPORTED_REQUESTABLE_TYPES_FOR_WORKFLOW = %w(Helpdesk::Ticket Itil::Problem Itil::Change Itil::Release)

      belongs_to_account
      belongs_to :requestable, polymorphic: true

      scope :cis, -> { where(item_type: [ITEM_TYPE[:assets], ITEM_TYPE[:devices], ITEM_TYPE[:resources]]) }
      scope :assets, -> { where(item_type: ITEM_TYPE[:assets]) }
      scope :devices, -> { where(item_type: ITEM_TYPE[:devices]) }
      scope :resources, -> { where(item_type: ITEM_TYPE[:resources]) }
      scope :services, -> { where(item_type: [ITEM_TYPE[:business_services]]) }
      scope :softwares, -> { where(item_type: [ITEM_TYPE_WITH_SOFTWARE[:softwares]]) }
      scope :itam_services, -> { where(item_type: ITEM_TYPE[:business_services]) }
      scope :impacted_itam_services, -> { where(added_by: ADDED_BY[:impacted_service_analyser], item_type: ITEM_TYPE[:business_services]) }
      scope :non_impacted_itam_services, -> { where.not(added_by: ADDED_BY[:impacted_service_analyser]) }
      scope :alert_management_cis, -> { where(added_by: ADDED_BY[:alert_management]) }
      scope :associated_tickets, lambda { |item_type, item_id|
        where('requestable_type IN (?) AND item_type = ? AND item_id = ?', %w(Helpdesk::Ticket Catalog::RequestedItem), item_type, item_id)
      }
      scope :associated_problems, lambda { |item_type, item_id|
        where('requestable_type = ? AND item_type = ? AND item_id = ?', 'Itil::Problem', item_type, item_id)
      }
      scope :associated_changes, lambda { |item_type, item_id|
        where('requestable_type = ? AND item_type = ? AND item_id = ?', 'Itil::Change', item_type, item_id)
      }
      scope :associated_releases, lambda { |item_type, item_id|
        where('requestable_type = ? AND item_type = ? AND item_id = ?', 'Itil::Release', item_type, item_id)
      }
      scope :devices, -> { where(item_type: ITEM_TYPE[:devices]) }
      after_commit :trigger_ticket_impact_analysis, on: [:create, :destroy], if: :ticket_impact_analysis?
      after_commit :trigger_change_impact_analysis, on: [:destroy], if: :change_impact_analysis?
      after_commit :trigger_workflow_job, on: :create, if: :trigger_workflow_job?
      after_commit :business_service_health_update, on: [:create, :destroy], if: :needs_health_update?
      central_publishable central_target: :itam_cmdb_request, blueprint: Itam::Cmdb::RequestBlueprint

      def item_type_name
        ITEM_TYPE_BY_ID_WITH_SOFTWARE.dig(item_type)
      end

      def item_name
        # RequestStore will have the item name if the ci is fetched through ConfigItemsReader in the same request lifecycle.
        Itam::Cache::ConfigItem.fetch_data_from_cache('item_data')&.dig(item_type_name, item_id, :name)
      end

      def parent_requestable
        (requestable_type == 'Catalog::RequestedItem') ? requestable.service_request : requestable
      end

      private

      def push_to_central_v2(params = collect_properties_v2)
        params[:associations] = blueprint.render_as_hash(self, view: :central_associations)
        super(params)
        generate_event_id
        super(requestable_central_params) if push_requestable_info_to_central? # sending tpcr update event to support advanced filters for destroy and loaner SR creation cases
      end

      def requestable_entity
        @req_entity ||= (requestable_type.eql?('Catalog::RequestedItem') ? requestable.service_request : requestable)
      end

      def change_actor_payload(params)
        system_user = Account.current.system_user_from_cache
        params[:actor_payload] = {id: system_user.id, name: 'System', type: Enrichment::Constant::USER_TYPE}
      end

      def requestable_central_params
        params = requestable_entity.collect_properties_v2
        change_actor_payload(params) if system_operation
        params
      end

      def push_requestable_info_to_central?
        (transaction_include_any_action?([:create]) && requestable_type == 'Catalog::RequestedItem') || (requestable && transaction_include_any_action?([:destroy]))
      end

      def push_to_central_v2?
        return false if archived_item_type?
        super
      end

      def archived_item_type?
        ARCHIVED_ITEM_TYPE.values.include?(item_type)
      end

      def trigger_workflow_job
        custom_model_change_key = (added_by_impacted_service_analyser? ? IMPACTED_BUSINESS_SERVICE_WORKFLOW_KEY : ITEM_TYPE_TO_CUSTOM_MODEL_CHANGE_WORKFLOW_KEY[ITEM_TYPE_BY_ID[item_type]])
        @model_changes[custom_model_change_key] = @model_changes[:item_id][1]
        requestable_type.eql?('Helpdesk::Ticket') ? enqueue_workflow_job : enqueue_itil_workflow_job
      end

      def trigger_workflow_job?
        @model_changes.present? && user_present? && supported_ci_type_for_workflow? && SUPPORTED_REQUESTABLE_TYPES_FOR_WORKFLOW.include?(requestable_type)
      end

      def supported_ci_type_for_workflow?
        ITEM_TYPE_TO_CUSTOM_MODEL_CHANGE_WORKFLOW_KEY.key?(ITEM_TYPE_BY_ID[item_type])
      end

      def current_user_id
        User.current.try(:id)
      end

      def self.cmdb_request_devices_item_type
        Account.current.itam_powered_from_device42? ? Itam::Cmdb::Request::ITEM_TYPE[:devices] : ::Cmdb::Request::ITEM_TYPE[:cmdb_config_item]
      end

      def trigger_ticket_impact_analysis
        worker_event_info = worker_event_initiator_additional_info[:alert_info] || {}
        SidekiqWorker.enqueue(Itam::Ticket::ImpactedServicesAnalyzer, { requestable_id: requestable_id, requestable_type: requestable_type, item_id: item_id, item_type: item_type, transaction_type: (persisted? ? :create : :destroy ), alert_event_info: worker_event_info  })
      end

      def trigger_change_impact_analysis
        Itam::Change::ImpactedServicesAnalyzerService.call(args: { id: requestable_id, assets_removed: [{ item_id: item_id, item_type: item_type }] })
      end

      def ticket_impact_analysis?
        account.features_included?(:service_awareness) &&
          'Helpdesk::Ticket'.freeze.eql?(requestable_type) &&
          (added_by_user? || added_by_alert_management?) &&
          (requestable.major_incident? || requestable.incident?)
      end

      def change_impact_analysis?
        'Itil::Change'.freeze.eql?(requestable_type) &&
          reanalyse_impacts && added_by_user? && destroyed?
      end

      def worker_event_initiator_additional_info
        {}.tap do |event_info|
          alert_info = RequestStore.read('health_status_event_info')
          event_info[:alert_info] = alert_info if alert_info.present? && (added_by_impacted_service_analyser? || added_by_alert_management?)
          event_info[:ticket_info] = {
            id: requestable.id,
            action: central_v2_operation
          }
        end
      end

      def business_service_health_update
        Rails.logger.info("message=updating health status for service, item_id=#{item_id}")
        SidekiqWorker.enqueue(Itam::BusinessService::ServiceHealthStatusUpdaterWorker, { item_id: item_id })
      end

      # when itom_shm_default_status is enabled, we skip this and follow ITOM SHM
      def needs_health_update?
        !account.itom_shm_default_status? &&
          requestable_type.eql?('Helpdesk::Ticket') &&
          (requestable.incident? || requestable.major_incident?) &&
          account.features_included?(:service_awareness) &&
          item_type.eql?(ITEM_TYPE[:business_services])
      end
    end
  end
end
