# frozen_string_literal: true

module Central
  class SyncCommand
    include ActiveModel::Validations
    include Central::Sync::Constants

    attr_reader :account_id, :model, :meta, :primary_key_offset
    attr_reader :created_at, :updated_at, :resolved_at, :closed_at, :display_id, :id
    attr_reader :ticket_id, :problem_id, :change_id, :release_id, :module_type, :user_id, :survey_id, :catalog_item_id, :service_request_id, :choice_id
    attr_reader :ci_type_id, :ci_type_field_id
    attr_reader :contract_id, :contract_type_id
    attr_reader :pipeline
    attr_reader :application_id, :config_item_id
    attr_reader :status

    def initialize(args)
      @account_id = args[:account_id]
      @model = args[:model]
      @meta = args[:meta]
      @primary_key_offset = args[:primary_key_offset]
      @created_at = args[:created_at]
      @updated_at = args[:updated_at]
      @resolved_at = args[:resolved_at]
      @closed_at = args[:closed_at]
      @display_id = args[:display_id]
      @id = args[:id]
      @user_id = args[:user_id]
      @ticket_id = args[:ticket_id]
      @problem_id = args[:problem_id]
      @change_id = args[:change_id]
      @release_id = args[:release_id]
      @survey_id = args[:survey_id]
      @ci_type_id = args[:ci_type_id]
      @ci_type_field_id = args[:ci_type_field_id]
      @catalog_item_id = args[:catalog_item_id]
      @service_request_id = args[:service_request_id]
      @contract_id = args[:contract_id]
      @contract_type_id = args[:contract_type_id]
      @pipeline = args[:pipeline] || 'central'
      @module_type = args[:module_type]
      @choice_id = args[:choice_id]
      @application_id = args[:application_id]
      @config_item_id = args[:config_item_id]
      @status = args[:status]
    end

    # validate :date_filters
    validates_presence_of :account_id, :model, :meta
    validates_inclusion_of :model, in: SYNC_MODELS, message: 'is not included in the list'
    validates_inclusion_of :pipeline, in: PIPELINE, message: 'is not included in the list'

    validates_with Central::AnyPresenceValidator, fields: %w(created_at updated_at resolved_at closed_at display_id id),
                   if: Proc.new { |record| record.model.eql?('ticket') }
    validates_with Central::AnyPresenceValidator, fields: %w(created_at updated_at display_id id),
                   if: Proc.new { |record| %w(change release problem config_item cmdb_contract).include?(record.model) }
    validates_with Central::AnyPresenceValidator, fields: %w(created_at updated_at display_id id status),
                   if: Proc.new { |record| record.model.eql?('catalog_item') }
    validates_with Central::AnyPresenceValidator, fields: %w(created_at updated_at id status),
                   if: Proc.new { |record| record.model.eql?('article') }
    validates_with Central::AnyPresenceValidator, fields: %w(created_at updated_at id),
                   if: Proc.new { |record| %w(cmdb_location ci_type department ticket_status group catalog_category survey ticket_field nested_ticket_field problem_field change_field release_field user application vendor application_category).include?(record.model) }
    validates_with Central::AnyPresenceValidator, fields: %w(created_at updated_at ticket_id problem_id change_id release_id id),
                   if: Proc.new { |record| %w(time_sheet task).include?(record.model) }
    validates_with Central::AnyPresenceValidator, fields: %w(created_at updated_at module_type id),
                   if: Proc.new { |record| record.model.eql?('status') }
    validates_with Central::AnyPresenceValidator, fields: %w(created_at updated_at module_type id),
                   if: Proc.new { |record| record.model.eql?('itil_nested_field') }
    validates_with Central::AnyPresenceValidator, fields: %w(created_at updated_at ticket_id change_id id),
                   if: Proc.new { |record| record.model.eql?('approval') }
    validates_with Central::AnyPresenceValidator, fields: %w(created_at updated_at ticket_id survey_id id),
                   if: Proc.new { |record| record.model.eql?('survey_result') }
    validates_with Central::AnyPresenceValidator, fields: %w(created_at updated_at id service_request_id),
                   if: Proc.new { |record| record.model.eql?('requested_item') }
    validates_with Central::AnyPresenceValidator, fields: %w(created_at updated_at id),
                   if: Proc.new { |record| record.model.eql?('requested_document') }
    validates_with Central::AnyPresenceValidator, fields: %w(id),
                   if: Proc.new { |record| record.model.eql?('tag') }
    validates_with Central::AnyPresenceValidator, fields: %w(ticket_id user_id id),
                   if: Proc.new { |record| record.model.eql?('tag_use') }
    validates_with Central::AnyPresenceValidator, fields: %w(created_at updated_at ci_type_id id),
                   if: Proc.new { |record| record.model.eql?('ci_type_field') }
    validates_with Central::AnyPresenceValidator, fields: %w(created_at updated_at ci_type_field_id id),
                   if: Proc.new { |record| record.model.eql?('nested_field') }
    validates_with Central::AnyPresenceValidator, fields: %w(created_at updated_at user_id id),
                   if: Proc.new { |record| record.model.eql?('agent') }
    validates_with Central::AnyPresenceValidator, fields: %w(created_at updated_at user_id application_id id),
                   if: Proc.new { |record| record.model.eql?('application_user') }
    validates_with Central::AnyPresenceValidator, fields: %w(catalog_item_id),
                   if: Proc.new { |record| record.model.eql?('catalog_item_form_field') }
    validates_with Central::AnyPresenceValidator, fields: %w(created_at updated_at contract_id id),
                   if: Proc.new { |record| record.model.eql?('contract_renewal') }
    validates_with Central::AnyPresenceValidator, fields: %w(created_at updated_at contract_type_id id),
                   if: Proc.new { |record| %w(contract_type contract_type_field).include?(record.model) }
    validates_with Central::AnyPresenceValidator, fields: %w(created_at updated_at id),
                   if: Proc.new { |record| %w(purchase_order purchase_order_item email_config time_off_request).include?(record.model) }
    validates_with Central::AnyPresenceValidator, fields: %w(created_at updated_at choice_id id),
                   if: Proc.new { |record| %w(ticket_source application_source application_user_source).include?(record.model) }
    validates_with Central::AnyPresenceValidator, fields: %w(created_at updated_at application_id config_item_id id),
                   if: Proc.new { |record| record.model.eql?('application_installation') }
    validates_with Central::AnyPresenceValidator, fields: %w(created_at updated_at id),
                   if: Proc.new { |record| record.model.eql?('contact_field)') }

    # Validate date range
    validates_each :created_at, :updated_at, :resolved_at, :closed_at, allow_nil: true do |record, attr, value|
      record.errors.add(attr, 'should have start and end date') and next unless ParamsHelper.hash_like?(value) && %i[start end].all? { |s| value[s].present? }
      s_date = Time.find_zone('UTC').parse(value[:start]) rescue (record.errors.add(attr, 'must be in valid format') and next)
      e_date = Time.find_zone('UTC').parse(value[:end]) rescue (record.errors.add(attr, 'must be in valid format') and next)
      record.errors.add(attr, 'end should be in the past') and next unless e_date.past?
      record.errors.add(attr, 'end date should be after the start date') and next if e_date < s_date
      record.errors.add(attr, "date range should not exceed #{MAX_HOURS} hours") unless (e_date.to_i - s_date.to_i) <= MAX_TIME_RANGE
    end

    validates_each :id, :display_id, :contract_id, :contract_type_id, :choice_id, :application_id, :config_item_id, :catalog_item_id, allow_nil: true do |record, attr, value|
      record.errors.add(attr, 'should be an array') and next unless value.is_a?(Array)
      record.errors.add(attr, 'should only have positive integers') unless value.all? { |i| i.is_a?(Integer) && i.positive? }
      record.errors.add(attr, "max limit should be upto #{MAX_IDS_LIMIT}") if value.size > MAX_IDS_LIMIT
    end

    validates_each :account_id, :ticket_id, :problem_id, :change_id, :release_id, :user_id, :survey_id, :service_request_id, :ci_type_id, :ci_type_field_id, :primary_key_offset, allow_nil: true do |record, attr, value|
      record.errors.add(attr, 'should be a positive integer') and next unless value.is_a?(Integer) && value.positive?
    end

    validates_each :module_type, allow_nil: true do |record, attr, value|
      record.errors.add(attr, 'should be a valid module name') and next unless CUSTOM_FIELD_MODULE_MAPPING.key?(value)
    end

    validate :status, :validate_status, if: -> { %w[article catalog_item].include?(model) }

    private

    # Validate status value for solution article & catalog item
    def validate_status
      return if status.blank?
      errors.add('status', 'should be a string') and return unless status.is_a?(String)
      case model
      when 'catalog_item'
        errors.add('status', 'should be a valid status') unless Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN.key?(status.to_sym)
      when 'article'
        errors.add('status', 'should be a valid status') unless Solution::Constants::STATUS_KEYS_BY_TOKEN.key?(status.to_sym)
      end
    end
  end
end
