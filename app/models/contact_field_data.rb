class ContactFieldData < ApplicationRecord
  self.table_name = "contact_field_data"
  self.primary_key = :id

  include Itil::SaveModelChanges
  include ::InstanceManagementConcerns::SandboxConcern

  serialize :text_uc02, Hash
  alias_attribute :history_column, :text_uc02
  belongs_to_account

  before_save :set_field_value
  after_commit :filter_req_gp_events, on: [:create, :update]
  after_commit :update_dependency_im_configuration, if: :reporting_manager_id_previously_changed?
  before_save :initialize_cf_text_blob
  handle_sandbox_operation parent_module: 'user', parent_column: :user_id

  #Used in Freshservice
  alias_attribute :reporting_manager_id, :long_uc01
  belongs_to :reporting_manager, :class_name => "User", :foreign_key => :long_uc01
  belongs_to :user, class_name: 'User', inverse_of: :flexifield

  stores_custom_field_data parent_id: :user_id, parent_class: 'User',
                            form_id: :contact_form_id, form_class: 'ContactForm',
                            custom_form_cache_method: :contact_form_from_current_account

  BLOB_COLUMNS = { cf_text_blob: { limit: 100, column_name: 'cf_tiny_text', start_index: 1 } }.freeze
  BLOB_COLUMN_NAME = BLOB_COLUMNS[:cf_text_blob][:column_name]
  JSON_PATCH_COLUMNS = [:cf_text_blob].freeze

  def self.json_patch_columns
    JSON_PATCH_COLUMNS
  end

  def contact_form_from_current_account
    (Account.current || account).contact_form
  end

  #Used in Freshservice
  def self.reporting_manager
    :long_uc01
  end

  def filter_req_gp_events
    return if user.agent? || user.deleted? || user.system_user?
    if @model_changes.include?(self.class.reporting_manager)
      action = (@model_changes.include?(:created_at) ? (self.reporting_manager_id.present? ? :add : nil) : :remove_and_add)
      if action
        process_group_filter(action)
        job_enqueued = true
      end
    end

    unless job_enqueued
      custom_dd_and_str_fields = contact_form_from_current_account.all_custom_fields_by_type([:custom_text, :custom_phone_number, :custom_dropdown])
      custom_dd_and_str_fields.each do |custom_field|
        if @model_changes.include?(custom_field.column_name.to_sym) || blob_field_changed?(@model_changes, custom_field.column_name)
          if @model_changes.include?(:created_at)
            process_group_filter(:add) and break if self.send(custom_field.name).present?
          else
            process_group_filter(:remove_and_add)
            break
          end
        end
      end
    end
  end

  def blob_field_changed?(changes, column_name)
    return false unless changes.include?(:cf_text_blob)

    old_change, new_change = changes[:cf_text_blob]
    (old_change || {})[column_name] != (new_change || {})[column_name]
  end

  def process_group_filter(action)
    #  Delay has been added to avoid race when multiple AddRequesterToGroups jobs are added to same user during create and update
    SidekiqWorker.enqueue_in(2.seconds, Workers::AddRequesterToGroups, { id: user_id,
                account_id: account_id, action: action, source: :itil_user_update })
  end

  private

  def set_field_value
    changes.keys.each do |column_name|
      send(:write_attribute, column_name.to_sym, safe_send(column_name).time) if column_name.starts_with?('cf_date') && safe_send(column_name).present?
      send(:write_attribute, column_name.to_sym, Helpdesk::HtmlSanitizer.clean(safe_send(column_name))) if Account.current.contact_form&.custom_dropdown_contact_fields&.find { |field| field.column_name == column_name } && safe_send(column_name).present?
    end
  end

  def update_dependency_im_configuration
    user_model = user.im_dependency_root
    return unless user_model.present? && user_model.safe_send(:can_populate_configuration?)
    user_model.populate_configuration(true)
  end

  def initialize_cf_text_blob
    self.cf_text_blob ||= {}
  end
end
