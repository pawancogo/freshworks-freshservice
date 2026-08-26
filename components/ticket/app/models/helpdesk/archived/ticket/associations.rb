# frozen_string_literal: true

module Helpdesk
  class Archived::Ticket
    module Associations
      extend ActiveSupport::Concern
   
    ASSOCIATION_TYPE = 'Helpdesk::ArchivedDB::Ticket'

  included do
    include ::Itam::Archived::Ticket::CmdbRequestsAssociation
    # overriding the polymorphic associations here
    has_many :notes, -> { where(notable_type: ASSOCIATION_TYPE) }, class_name: 'Helpdesk::Archived::Note', foreign_key: 'notable_id', dependent: :destroy
    has_many :requested_catalog_items, class_name: 'Catalog::Archived::RequestedItem', foreign_key: :service_request_id, dependent: :destroy, inverse_of: :archived_service_request
    has_many :attachments, -> { where(attachable_type:  ASSOCIATION_TYPE) } , class_name: 'Helpdesk::Attachment', foreign_key: 'attachable_id', dependent: :destroy
    has_many :time_sheets, -> { where(workable_type:  ASSOCIATION_TYPE); order(:executed_at) }, class_name: 'Helpdesk::TimeSheet', foreign_key: 'workable_id', dependent: :destroy
    has_many :itil_tasks, -> { where(taskable_type:  ASSOCIATION_TYPE) }, class_name: 'Itil::ItTask', foreign_key: 'taskable_id', dependent: :destroy
    has_many :approvals, -> { where(approvable_type:  ASSOCIATION_TYPE) }, class_name: 'Itil::Approval', foreign_key: 'approvable_id', dependent: :destroy
    has_many :cmdb_requests, -> { where(requestable_type:  ASSOCIATION_TYPE) }, class_name: 'Cmdb::Request', foreign_key: 'requestable_id', dependent: :destroy
    has_many :tag_uses, -> { where(taggable_type:  ASSOCIATION_TYPE) }, class_name: 'Helpdesk::TagUse', foreign_key: 'taggable_id', dependent: :destroy
    has_many :survey_results, -> { where(surveyable_type:  ASSOCIATION_TYPE) }, class_name: 'SurveyResult', foreign_key: 'surveyable_id'
    has_many :public_notes, -> { where(notable_type:  ASSOCIATION_TYPE, private:  false, deleted: false) },
             class_name: 'Helpdesk::Note', foreign_key: 'notable_id'
    has_many :cmdb_impacted_services, -> { archived_impacted_service_requests }, class_name: 'Cmdb::Request', foreign_key: 'requestable_id'

    has_many :ticket_responders, class_name: 'Helpdesk::TicketResponder', dependent: :delete_all, inverse_of: :archive_ticket
    accepts_nested_attributes_for :ticket_responders

    has_one :ticket_archived_data, class_name: 'Helpdesk::ArchivedDB::Ticket', dependent: :destroy
    has_many :cloud_files, -> { where(droppable_type:  ASSOCIATION_TYPE) }, class_name: 'Helpdesk::CloudFile', foreign_key: 'droppable_id', dependent: :destroy

    has_many :application_requests, -> { where(requestable_type: ASSOCIATION_TYPE) }, class_name: 'Cmdb::ApplicationRequest',
             foreign_key: 'requestable_id', dependent: :destroy
    has_many :activities, -> { where(notable_type:  ASSOCIATION_TYPE) }, class_name: 'Helpdesk::Activity', foreign_key: 'notable_id', dependent: :destroy
  end
    # this is dummy model and object is loaded from lego. Because of this, through association is not firing join query.
    # has_many :minor_tickets, through: :minor_tickets_association
    # has_one  :major_ticket, through: :major_tickets_association
    # has_many :config_items, -> { where(deleted: false, disabled: false) }, class_name: "Cmdb::ConfigItem", through: :cmdb_requests, source: :item
    def minor_tickets
      Account.current.tickets.joins('INNER join helpdesk_major_minor_tickets on helpdesk_tickets.id = helpdesk_major_minor_tickets.minor_ticket_id').
        where("helpdesk_major_minor_tickets.account_id = #{Account.current.id}
             AND helpdesk_major_minor_tickets.major_ticket_id = #{id}")
    end

    def minor_archived_tickets
      Account.current.archived_tickets.joins('INNER join helpdesk_major_minor_tickets on ticket_archived_data.ticket_id = helpdesk_major_minor_tickets.minor_ticket_id').
        where("helpdesk_major_minor_tickets.account_id = #{Account.current.id}
             AND helpdesk_major_minor_tickets.major_ticket_id = #{id}")
    end

    def major_ticket
      Account.current.tickets.joins('INNER join helpdesk_major_minor_tickets on helpdesk_tickets.id = helpdesk_major_minor_tickets.major_ticket_id').
        where("helpdesk_major_minor_tickets.account_id = #{Account.current.id}
             AND helpdesk_major_minor_tickets.minor_ticket_id = #{id}").first
    end

    def major_archived_ticket
      Account.current.archived_tickets.joins('INNER join helpdesk_major_minor_tickets on ticket_archived_data.ticket_id = helpdesk_major_minor_tickets.major_ticket_id').
        where("helpdesk_major_minor_tickets.account_id = #{Account.current.id}
             AND helpdesk_major_minor_tickets.minor_ticket_id = #{id}").first
    end

    def problem
      Account.current.problems.joins('INNER join itil_tickets on itil_tickets.problem_id = itil_problems.id').
        where("itil_tickets.account_id = #{Account.current.id}
          AND itil_tickets.archived = 1
          AND itil_tickets.ticket_id = #{id}").first
    end

    def config_items
      Account.current.config_items.joins('INNER join cmdb_requests on cmdb_config_items.id = cmdb_requests.item_id').
        where("cmdb_config_items.deleted = false
             AND cmdb_config_items.disabled = false
             AND cmdb_requests.item_type = 1
             AND cmdb_requests.account_id = #{Account.current.id}
             AND cmdb_requests.requestable_id = #{id}
             AND cmdb_requests.requestable_type = '#{ASSOCIATION_TYPE}'")
    end

    def loaned_assets
      Account.current.config_items.joins('INNER JOIN cmdb_requests ON cmdb_config_items.id = cmdb_requests.item_id
        INNER JOIN catalog_requested_items ON cmdb_requests.requestable_id = catalog_requested_items.id').
          where("cmdb_config_items.deleted = false
                AND cmdb_config_items.disabled = false
                AND cmdb_requests.item_type = 1
                AND cmdb_requests.account_id = #{Account.current.id}
                AND catalog_requested_items.account_id = #{Account.current.id}
                AND catalog_requested_items.service_request_id = #{id}
                AND cmdb_requests.requestable_type = 'Catalog::RequestedItem'")
    end

    def tags
      Account.current.tags.joins('INNER join helpdesk_tag_uses on helpdesk_tag_uses.tag_id = helpdesk_tags.id').
        where("helpdesk_tag_uses.account_id = #{Account.current.id}
             AND helpdesk_tag_uses.taggable_id = #{id}")
    end

    def purchase_orders
      Account.current.purchase_orders.joins('INNER join purchase_order_associations on purchase_orders.id = purchase_order_associations.purchase_order_id').
        where("purchase_order_associations.account_id = #{Account.current.id}
             AND purchase_order_associations.module_id = #{::Pom::PurchaseOrderAssociation::MODULE_TYPES[:ticket]}
              AND purchase_order_associations.item_id = #{id} ")
    end

    def successor_tickets
      Account.current.tickets.joins('INNER join ticket_mappings on helpdesk_tickets.id = ticket_mappings.successor_ticket_id').
        where("ticket_mappings.account_id = #{Account.current.id}
             AND ticket_mappings.predecessor_ticket_id = #{id}")
    end

    def successor_archived_tickets
      Account.current.archived_tickets.joins('INNER join ticket_mappings on ticket_archived_data.ticket_id = ticket_mappings.successor_ticket_id').
        where("ticket_mappings.account_id = #{Account.current.id}
             AND ticket_mappings.predecessor_ticket_id = #{id}")
    end

    def workload_data
      Account.current.workload_data.where(entity_id: id, entity_type: 'Helpdesk::Ticket')
    end

    def applications
      Account.current.cmdb_applications.joins('INNER JOIN cmdb_requests ON cmdb_applications.id = cmdb_requests.item_id AND
        cmdb_applications.account_id = cmdb_requests.account_id').
        where("cmdb_applications.account_id = #{Account.current.id}
               AND cmdb_requests.account_id = #{Account.current.id}
               AND cmdb_requests.item_type = #{Cmdb::Request::ITEM_TYPE[:cmdb_application]}
               AND cmdb_requests.requestable_id = #{id}
               AND cmdb_requests.requestable_type = '#{ASSOCIATION_TYPE}'
               AND cmdb_applications.deleted = FALSE")
    end

    def itil_problems
      Account.current.problems.joins('INNER join itil_module_mappings on itil_problems.id = itil_module_mappings.secondary_item_id AND itil_module_mappings.account_id = itil_problems.account_id').
        where("itil_problems.account_id = #{Account.current.id}
          AND itil_module_mappings.primary_item_id = #{id}
          AND itil_module_mappings.primary_item_type = '#{ASSOCIATION_TYPE}'
          AND itil_module_mappings.secondary_item_type = 'Itil::Problem'")
    end

    def itil_changes
      Account.current.itil_changes.joins('INNER join itil_module_mappings on itil_changes.id = itil_module_mappings.secondary_item_id AND itil_module_mappings.account_id = itil_changes.account_id').
        where("itil_changes.account_id = #{Account.current.id}
          AND itil_module_mappings.primary_item_id = #{id}
          AND itil_module_mappings.primary_item_type = '#{ASSOCIATION_TYPE}'
          AND itil_module_mappings.secondary_item_type = 'Itil::Change'")
    end

    def itil_change_causes
      Account.current.itil_changes.joins('INNER join itil_module_mappings on itil_changes.id = itil_module_mappings.secondary_item_id AND itil_module_mappings.account_id = itil_changes.account_id').
        where("itil_changes.account_id = #{Account.current.id}
          AND itil_module_mappings.primary_item_id = #{id}
          AND itil_module_mappings.primary_item_type = '#{ASSOCIATION_TYPE}'
          AND itil_module_mappings.secondary_item_type = 'Itil::ChangeCause'")
    end

    def itil_module_mappings
      account.itil_module_mappings.where("itil_module_mappings.primary_item_id = #{id} and primary_item_type = '#{ASSOCIATION_TYPE}'")
    end
    end
  end
end
