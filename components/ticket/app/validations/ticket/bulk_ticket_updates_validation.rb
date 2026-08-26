# frozen_string_literal: true
class Ticket::BulkTicketUpdatesValidation < ApiValidation
  attr_reader :ids, :source, :status, :urgency, :impact, :priority, :group_id, :responder_id, :department_id,
              :tags, :category, :sub_category, :item_category, :custom_fields, :reply, :body, :user_id, :attachments,
              :shared_attachments, :cloud_file_attachments

  validates :ids, required: true
  validates :ids, :attachments, :shared_attachments, data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0} }
  validates :cloud_file_attachments, data_type: {rules: Array}, array: { data_type: { rules: Hash } }

  validates :source, data_type: { rules: Integer }, custom_inclusion: { in: proc { |x| x.sources } }
  validates :status, data_type: { rules: Integer }, custom_inclusion: { in: proc { |x| x.statuses } }
  validates :urgency, data_type: { rules: Integer }, custom_inclusion: { in: ::Ticket::ApiTicketConstants::URGENCIES }
  validates :impact, data_type: { rules: Integer }, custom_inclusion: { in: ::Ticket::ApiTicketConstants::IMPACTS }
  validates :priority, data_type: { rules: Integer }, custom_inclusion: { in: ::Ticket::ApiTicketConstants::PRIORITIES }

  validates :user_id, :group_id, :responder_id, :department_id, custom_numericality: { only_integer: true, greater_than: 0 }
  validates :body, :category, :sub_category, :item_category, data_type: { rules: String }
  validates :tags, data_type: { rules: Array }, allow_nil: true, array: { data_type: { rules: String }, custom_length: { maximum: ApiConstants::TAG_MAX_LENGTH_STRING } }
  validates :custom_fields, :reply, data_type: { rules: Hash }
  validates :body, :user_id, required: true, if: -> { reply.present? }

  validate :check_tickets_count, unless: -> { errors[:ids].present? }
  validate :urgency_feature?, if: -> { urgency.present? && errors[:urgency].blank? }
  validate :impact_feature?, if: -> { impact.present? && errors[:impact].blank? }
  validate :default_category_feature?, if: -> { category.present? || sub_category.present? || item_category.present? }

  def initialize(request_params)
    self.skip_hash_params_for_parameters = ['custom_fields']
    super(request_params)
  end

  def sources
    Account.current.ticket_sources_from_cache.map(&:choice_id)
  end

  def statuses
    Account.current.ticket_status_values_from_cache.map(&:status_id)
  end

  def check_tickets_count
    max_count = ::Ticket::ApiTicketConstants::BULK_ACTION_LIMIT
    errors.add(:ids, :max_ticket_count_limit_exceeded) if ids.length > max_count
  end

  %w(urgency impact).each do |f|
    define_method("#{f}_feature?") do
      unless Account.current.urgency_impact_present?
        errors.add(f.to_sym, :require_feature_for_attribute, attribute: "#{f}", feature: :urgency_impact, code: :inaccessible_field)
      end
    end
  end

  def default_category_feature?
    return if Account.current.features_included?(:default_category)
    errors.add(:default_category, :require_feature_for_attribute, attribute: 'default_category', feature: :default_category, code: :inaccessible_field)
  end
end
