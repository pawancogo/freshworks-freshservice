# frozen_string_literal: true
class Cmdb::ApplicationUser < ApplicationRecord
  include Software::SamHelper
  include Software::SoftwareUsageCalculator
  include ::UtilityConcerns::CentralService
  include Software::SoftwareUserAdditionalDataHelper
  include Workflow::Inherits::HasWorkflow

	self.table_name = "cmdb_application_users"
	self.primary_key = :id

  USER_STATE = {
    0 => 'Inactive',
    1 => 'Active'
  }.freeze

  attr_accessor :source_list, :correlation_id, :bulk_operation

	belongs_to_account

	belongs_to :application, class_name: "Cmdb::Application"
	belongs_to :user, class_name: "User"
	belongs_to :license, class_name: "Cmdb::Contract", foreign_key: :contract_id

  has_one :additional_data, class_name: 'Cmdb::ApplicationUserAdditionalData', foreign_key: :application_user_id, dependent: :destroy
	has_many :source_mappings, -> {
		where( item_type: Cmdb::SourceMapping::ITEM_TYPES[:application_user] )
	}, class_name: "Cmdb::SourceMapping", dependent: :destroy, foreign_key: :item_id
	has_many :sources, through: :source_mappings, source: :application_user_source

  scope :active, -> { where(staleness: false) }
  alias_attribute :state, :staleness
  alias_attribute :display_id, :id
  alias_attribute :contract, :contract_id

  accepts_nested_attributes_for :additional_data, allow_destroy: true

  delegate :name, :email, to: :user, prefix: :user
  delegate :data, to: :additional_data, allow_nil: true
  delegate :user_usage_columns_fixed?, to: :application

	validates_presence_of :application_id, :user_id
	validate :validate_application_and_license, if: :contract_id_changed?

  handle_record_not_unique(index: 'index_cmdb_application_users_on_account_id_app_id_user_id', message: {
    base: [message: I18n.t('cmdb.applications.errors.application_user_present'), code: :application_user_present ]
  })

  after_save :manipulate_application_user_source
  after_create :update_application_user_count, unless: :bulk_operation
  after_destroy :update_application_user_count, unless: :bulk_operation
  after_commit :mark_application_for_resync, on: [:create, :destroy], unless: :bulk_operation
  before_save :set_allocated_date, unless: :allocated_date
  before_save :nullify_allocated_date, unless: :contract_id

  central_publishable central_target: :cmdb_application_user, blueprint: Software::ApplicationUserBlueprint

	def source_names
  sources.map(&:name)
	end

  Software::ApplicationUserConstants::DI_USER_USAGE_COLUMNS_BY_APP_NAME['microsoft 365'].each do |field|
    # TO-DO: Update the loop to define class methods for fields of respective integration. Current implementation supports microsoft 365
    define_method(field) do
      data&.with_indifferent_access.try(:[], :usage)&.find { |hsh| hsh[:key].eql?(field.titleize) }.try(:[], :value)
    end
  end

  def user_department_name
    user.departments.last.try(:name)
  end

  def user_department_id
    user.departments.last.try(:id)
  end

  def source_id
    sources&.first&.choice_id
  end

  def source_value
    sources&.first&.value
  end

  def license_name
    license.try(:name) if account.features_included?(:contract)
  end

  def user_state
    return I18n.t('accounts.show.inactive') if staleness?
    I18n.t('accounts.show.active')
  end
  def staleness_state
    staleness ? "Inactive" : "Active"
  end

  def user_staleness_value
    staleness? ? Software::ApplicationUserConstants::USER_STALENESS_STATE.key('Inactive') : Software::ApplicationUserConstants::USER_STALENESS_STATE.key('Active')
  end

  def fixed_usage_columns_data
    fixed_coulmns = Software::ApplicationUserConstants::DI_USER_USAGE_COLUMNS_BY_APP_NAME[application.lookup_name]
    {}.tap do |hs|
      fixed_coulmns.each do |column_name|
        hs[column_name] = processed_usage_data[column_name]
      end
    end
  end

  def collect_properties_v2(options = {})
    params = super(options)
    params
  end

  def application_field(args)
    application.safe_send((args[:name] == 'software_name') ? 'id' : args[:name])
  end

  def application_user_usage_field(args)
    column_name = args[:name].split('_')[0..-2].join('_')
    fixed_usage_columns_data[column_name]
  end

  def user_field(args)
    user.safe_send(args[:name])
  end

  def to_liquid
    @application_user_drop ||= Software::ApplicationUserDrop.new self
  end

  def can_process_wf_after_create?
    # return false as no event workflow is present for application user
    false
  end

  def can_process_wf_after_update?
    # return false as no event workflow is present for application user
    false
  end

  def can_process_wf_after_destroy?
    # return false as no event workflow is present for application user
    false
  end

  def human_display_id
    "SoftwareUser-#{user_name}"
  end

	private

  def validate_application_and_license
    return true if contract_id.nil?
    errors.add(:license_id, I18n.t('cmdb.applications.no_matches_found_applications')) unless application.managed?
    errors.add(:license_id, message: I18n.t('cmdb.applications.errors.invalid_license'), code: :invalid_license) unless application.licenses.active.exists?(id: contract_id)
    errors.add(:license_id, message: I18n.t('cmdb.applications.errors.invalid_license_count'), code: :invalid_license_count) if license.license_count.present? && (license.license_count <= license.application_users.count)
  end

  def create_or_update_sources
    if source_list.is_a? Array
      Rails.logger.info("Account Id [#{Account.current.id}] Application Id [#{application_id}] Application User Id [#{id}] CMDB application user sources: #{source_list}") if source_list.length > 1
      [Cmdb::ApplicationUserSource.find_or_create_by(value: source_list.first)]
    else
      [Cmdb::ApplicationUserSource.find_or_create_by(value: source_list)]
    end
  end

  def manipulate_application_user_source
    # if source_list is nil do nothing
    return if source_list.nil?
    if source_list.present?
      self.sources = create_or_update_sources
    else
      self.sources = []
    end
  end

  def set_allocated_date
    self.allocated_date = Time.zone.now if contract_id.present?
  end

  def nullify_allocated_date
    self.allocated_date = nil
  end

  def processed_usage_data
    @processed_usage_data ||= {}.tap do |hs|
      return {} unless data.present?
      data['usage'].each do |column|
        key = column['key'].gsub(' ', '_').downcase
        hs[key] = column['value']
        hs[key] = "#{hs[key]} #{column['metric']}" if column['metric'].present?
        hs[key] = column['value'].to_s + '%' if application.lookup_name == "zoom" && column['key'] == "Meetings Hosted >40 Mins (%)" && column['value'].is_a?(Integer)
      end
    end
  end

  def mark_application_for_resync
    application&.mark_for_resync
  end

  def update_application_user_count
    application&.update_users_count
  end
end
