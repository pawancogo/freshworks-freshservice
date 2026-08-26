  # frozen_string_literal: true
  class Ticket::MigrationTicketValidation < ::Ticket::TicketValidation
    include Ticket::MigrationDateValConcern

    attr_accessor :created_at, :pending_since, :updated_at,
                  :resolved_at, :assigned_at, :first_assigned_at, :closed_at, :import_id

    validate :import_id_exists?, if: :import_id, on: :create
    validates :created_at, date_time: { required: true }
    validate :created_at_gt_current_time , if: :created_at
    validates :pending_since, :due_by, :fr_due_by, :assigned_at , :first_assigned_at , :resolved_at , :closed_at , :updated_at , date_time: { allow_nil: true }
    validate :validate_ticket_states
    validate :ticket_pending?, if: :pending_since
    validate :ticket_resolved?, if: :resolved_at
    validate :ticket_closed?, if: :closed_at

    def validate_ticket_states
      ::Ticket::ApiTicketConstants::DATETIME_ATTRIBUTES.each do |attribute|
        if safe_send(attribute).present? && errors[attribute].blank?
          validate_ticket_state_attribute(safe_send(attribute), attribute)
        end
      end
    end

    def validate_ticket_state_attribute(attribute, key)
      if updated_at_valid?(attribute, key)
        errors.add(key, :gt_updated_and_now)
      elsif created_at_valid?(attribute, key)
        errors.add(key, :gt_created_and_current)
      end
    end

    def import_id_exists?
      ticket = Account.current.tickets.find_by(import_id: import_id)
      errors.add(:import_id, :import_id_exists, id: import_id) if ticket.present?
    end

    def created_at_gt_current_time
      errors.add(:created_at, :lt_now) if created_at > Time.zone.now.utc
    end

    # overriding below 2 functions eventhough we 've in base  because it is always setting current time
    def due_by_gt_created_at
      errors.add(:due_by, :gt_created_and_now) if due_by < (created_at || Time.zone.now)
    end

    def fr_due_gt_created_at
      errors.add(:fr_due_by, :gt_created_and_now) if fr_due_by < (created_at || Time.zone.now)
    end

    def ticket_pending?
      errors.add(:pending_since, :cant_set_pending_since) if status.to_i != ::Ticket::ApiTicketConstants::PENDING
    end

    def ticket_resolved?
      errors.add(:resolved_at, :cant_set_resolved_at)  if status.to_i != ::Ticket::ApiTicketConstants::RESOLVED
    end

    def ticket_closed?
      errors.add(:closed_at, :cant_set_closed_at) if status.to_i != ::Ticket::ApiTicketConstants::CLOSED
    end

    # def required_default_fields
    #   ticket_fields.select { |x| x.name.eql?('description') || x.name.eql?('subject') || x.name.eql?('created_at') || x.name.eql?('import_id') }
    # end

    def disallowed_status?
      false
    end

    def updated_at_valid?(attribute, key)
      !key.eql?('updated_at') && updated_at && attribute > updated_at
    end

    def created_at_valid?(attribute, key)
      !key.eql?('created_at') && ((attribute < created_at) || (attribute > Time.zone.now.utc))
    end

    def attributes_to_be_stripped
      ::Ticket::ApiTicketConstants::ATTRIBUTES_TO_BE_STRIPPED
    end
  end
