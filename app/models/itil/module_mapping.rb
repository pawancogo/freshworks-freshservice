# frozen_string_literal: true
module Itil
  class ModuleMapping < ApplicationRecord
    include ::UtilityConcerns::CentralService
    include Itil::ModelMethods
    include Itil::Public::Concerns::AssociationUpdater

    self.table_name = 'itil_module_mappings'
    self.primary_key = :id

    MODULES_CLASS_MAP = {
      ticket: 'Helpdesk::Ticket',
      change: 'Itil::Change',
      change_cause: 'Itil::ChangeCause',
      problem: 'Itil::Problem',
      journey_request: 'Journey',
      archived_ticket: 'Helpdesk::ArchivedDB::Ticket'
    }.freeze

    ASSOCIATION_TYPE_MAPPER_HASH = {
      ticket_change: {
        associated_object_type_for_central: %w(Itil::Change associated_ticket),
        activity_comment_type: 'ticket',
        ticket: {
          description: 'itil.activities.change.%{association_type}_incident.%{description_type}',
        },
        change: {
          description: 'itil.activities.incident.initiate.%{association_type}_change.%{description_type}'
        },
        email_notification: {
          attached: Itil::EmailNotification::NEW_INCIDENT_ASSOCIATED_TO_CHANGE,
          detached: Itil::EmailNotification::INCIDENT_DETACHED_FROM_CHANGE
        }
      },
      ticket_change_cause: {
        associated_object_type_for_central: %w(Itil::Change change_caused_incident),
        activity_comment_type: 'incident',
        ticket: {
          description: 'itil.activities.change.%{association_type}_incident.%{description_type}',
        },
        change_cause: {
          description: 'itil.activities.incident.caused_by.%{association_type}_change.%{description_type}'
        },
        email_notification: {
          attached: Itil::EmailNotification::NEW_INCIDENT_ASSOCIATED_TO_CHANGE,
          detached: Itil::EmailNotification::INCIDENT_DETACHED_FROM_CHANGE
        }
      },
      ticket_problem: {
        associated_object_type_for_central: %w(Itil::Problem associated_ticket),
        activity_comment_type: 'incident',
        ticket: {
          description: 'itil.activities.problem.%{association_type}_incident.%{description_type}'
        },
        problem: {
          description: 'itil.activities.incident.%{association_type}_problem.%{description_type}'
        },
        email_notification: {
          attached: Itil::EmailNotification::NEW_INCIDENT_ASSOCIATED_TO_PROBLEM,
          detached: Itil::EmailNotification::INCIDENT_DETACHED_FROM_PROBLEM
        }
      },
      change_problem: {
        associated_object_type_for_central: %w(problem change),
        activity_comment_type: 'change',
        problem: {
          description: 'itil.activities.change.%{association_type}_problem.%{description_type}'
        },
        change: {
          description: 'itil.activities.problem.%{association_type}_change.%{description_type}'
        },
        email_notification: {
          attached: Itil::EmailNotification::NEW_PROBLEM_ASSOCIATED_TO_CHANGE,
          detached: Itil::EmailNotification::PROBLEM_DETACHED_FROM_CHANGE
        }
      },
      ticket_journey_request: {
        associated_object_type_for_central: %w(JourneyRequest associated_ticket)
      }
    }.deep_freeze

    before_destroy :cache_association

    handle_record_not_unique(index: 'index_acc_id_primary_secondary', message: { primary_item_id: :taken })

    belongs_to_account
    belongs_to :primary_requestable, foreign_key: 'primary_item_id', foreign_type: 'primary_item_type', polymorphic: true
    belongs_to :secondary_requestable, foreign_key: 'secondary_item_id', foreign_type: 'secondary_item_type', polymorphic: true
    after_commit :create_dashboard_activity, on: [:create, :destroy], if: :should_create_dashboard_activity?
    after_commit :notify_association_watchers, on: [:create, :destroy], if: :should_notify_association_watchers?
    central_publishable on: [:create, :destroy]
    after_commit :update_es_index, on: [:create, :destroy], if: :requestable_objects_present?
    handle_associations_updated_at parent_entity: :secondary_requestable, update_when: proc { secondary_requestable.is_a?(Itil::Problem) }

    def create_dashboard_activity
      model_data_hash = activity_data_hash
      activity_hash = model_data_hash["#{MODULES_CLASS_MAP.key(secondary_item_type)}_id".to_sym]
      return unless activity_hash.key?(:log_for)
      model_obj = activity_hash[:log_for]
      create_log(model_obj, activity_hash) if model_obj && activity_hash[:owner]
      return unless activity_hash.dig(:self_log_hash, :log_for)
      activity_hash.merge!(activity_hash[:self_log_hash])
      create_log(activity_hash[:self_log_hash][:log_for], activity_hash)
    end

    private

    def cache_association
      primary_requestable
      secondary_requestable
    end

    def association_action
      @association_action ||= (transaction_include_any_action?([:destroy]) ? :detached : :attached)
    end

    def associated_object_type(item)
      mapper_array = ASSOCIATION_TYPE_MAPPER_HASH[module_mapper.to_sym][:associated_object_type_for_central]
      primary_item_type.eql?(item.class.name) ? mapper_array[1] : mapper_array[0]
    end

    def push_to_central_v2?
      requestable_objects_present?
    end

    def requestable_objects_present?
      primary_requestable.present? && secondary_requestable.present?
    end

    def push_to_central_v2
      collect_model_changes
      event_uuid ||= generate_event_id
      primary_requestable.event_uuid = event_uuid
      secondary_requestable.event_uuid = event_uuid
      super(requestable_central_params(:primary_requestable))
      super(requestable_central_params(:secondary_requestable))
    end

    def update_es_index
      primary_requestable.update_es_index
      secondary_requestable.update_es_index
    end

    def collect_model_changes
      @collected_model_changes ||= (
        begin
          super()
          @central_changes.merge!(primary_requestable: get_itil_association_model_changes(secondary_requestable), secondary_requestable: get_itil_association_model_changes(primary_requestable))
        rescue => e
          @central_changes = nil
          Rails.logger.info("Error while collecting model changes #{e.inspect}")
        end
      )
    end

    def get_itil_association_model_changes(item)
      item_details = {type: associated_object_type(item) , mapping_type: module_mapper}
      construct_model_changes(item, item_details, {})
    end

    def construct_model_changes(item , item_details, itil_model_changes)
      if ticket_update_payload?(item)
        itil_model_changes.merge!("#{association_action}_association": [item_details.merge(id: secondary_requestable.display_id, name: item.subject)])
        itil_model_changes.merge!(association_action => item_details.merge(id: secondary_requestable.id, display_id: secondary_requestable.display_id, name: item.subject))
      else
        item_details.merge!(title_name_for_model_change(item) => item.subject, display_id: item.display_id, id: item.id)
        itil_model_changes.merge!(association_action => item_details)
      end
      itil_model_changes
    end

    def ticket_update_payload?(item)
      primary_requestable.is_a?(Helpdesk::Ticket) && !item.is_a?(Helpdesk::Ticket)
    end

    def title_name_for_model_change(item)
      (item.class.name.eql?('Itil::Problem') || item.class.name.eql?('Helpdesk::Ticket')) ? :subject : :title
    end

    def module_mapper
      @module_mapper ||= "#{MODULES_CLASS_MAP.key(primary_item_type)}_#{MODULES_CLASS_MAP.key(secondary_item_type)}"
    end

    def requestable_central_params(requestable_type = :primary_requestable)
      params = send(requestable_type).collect_properties_v2
      params[:central_changes][:model_changes] = @central_changes[requestable_type]
      params
    end

    def push_parent_entity_changes_to_central
      return unless parent_entity_changes
      @central_changes ||= {}
      @central_changes[:secondary_requestable] ||= {}
      @central_changes[:secondary_requestable].merge!( parent_entity_changes)
    end

    def activity_data_hash
      @data_hash ||= begin
        modify_data_hash_value(generate_activity_hash)
      end
    end

    def modify_data_hash_value(data_hash_value)
      comment_type = ASSOCIATION_TYPE_MAPPER_HASH[module_mapper.to_sym][:activity_comment_type]
      data_hash_value.each do |_ , value|
        next unless value[:log_for]
        itil_comment = construct_itil_comment_path(value, comment_type)
        value[:activity_data].merge!(itil_comment[:secondary])
        value[:self_log_hash][:activity_data].merge!(itil_comment[:primary]) if value.key?(:self_log_hash)
      end
    end

    def construct_itil_comment_path(value, comment_type)
      {
        secondary: itil_comment_path_hash(value[:log_for].class.name, value[:log_for].display_id, comment_type, primary_requestable.display_id),
        primary: itil_comment_path_hash(comment_type, primary_requestable.display_id, value[:log_for].class.name, value[:log_for].display_id)
      }
    end

    def generate_activity_hash
      attach_type = association_action.eql?(:attached) ? 'linked_to' : 'detached_from'
      module_mapper_hash = ASSOCIATION_TYPE_MAPPER_HASH[module_mapper.to_sym]
      primary_desc = module_mapper_hash.dig(module_class(primary_item_type), :description) % {association_type: attach_type, description_type: 'short'}
      secondary_short_desc = module_mapper_hash.dig(module_class(secondary_item_type), :description) % {association_type: attach_type, description_type: 'short'}
      secondary_long_desc = module_mapper_hash.dig(module_class(secondary_item_type), :description) % {association_type: attach_type, description_type: 'long'}
      get_activity_hash({short_desc: secondary_short_desc, long_desc: secondary_long_desc, primary_desc: primary_desc})
    end

    def module_class(type)
      MODULES_CLASS_MAP.key(type).to_sym
    end

    def get_activity_hash(hash_data)
      {
        "#{MODULES_CLASS_MAP.key(secondary_item_type)}_id".to_sym => {
          owner: User.current,
          description: hash_data[:long_desc],
          short_desc: hash_data[:short_desc],
          activity_data: {},
          self_log_hash: {
            short_desc: hash_data[:primary_desc],
            activity_data: {},
            log_for: primary_requestable
          },
          log_for: secondary_requestable
        }
      }
    end

    def create_log(model_obj, data_hash)
      model_obj.activities.create(description: data_hash[:description], short_descr: data_hash[:short_desc], user: data_hash[:owner], activity_data: data_hash[:activity_data])
    end

    def notify_association_watchers
      notification_type = ASSOCIATION_TYPE_MAPPER_HASH.dig(module_mapper.to_sym, :email_notification, association_action)
      primary_obj, secondary_obj, associated_to = module_mapper.eql?('change_problem') ? [secondary_requestable, primary_requestable, 'problem'] : [primary_requestable, secondary_requestable, 'incident']
      send_notification(notification_type, primary_obj, secondary_obj, {associated_to: associated_to})
    end

    def send_notification(notification_type, primary_obj, secondary_obj, options = {})
      Itil::Notifier.send_with_sidekiq(notification_method, notification_type, primary_obj, secondary_obj, options) if agent_notification_enabled?(notification_type, primary_obj)
    end

    def notification_method
      association_action.eql?(:attached) ? :notify_linking_associations : :notification_for_detaching_association
    end

    def agent_notification_enabled?(notification_type, primary_obj)
      e_notification = primary_obj.workspace.email_notifications.find_by(notification_type: notification_type)
      e_notification.agent_notification?
    end

    def should_create_dashboard_activity?
      requestable_objects_present? && module_mapper != 'ticket_journey_request'
    end

    def should_notify_association_watchers?
      requestable_objects_present? && module_mapper != 'ticket_journey_request'
    end
  end
end
