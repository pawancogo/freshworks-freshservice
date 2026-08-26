# frozen_string_literal: true
class ApiAnnouncementValidation < ApiValidation
  attr_accessor :id, :title, :body_html, :visibility, :send_email, :cc_list, :state, :resend_email, :visible_from, :visible_till,
                :created_by, :group_ids, :department_ids, :groups, :departments, :additional_emails, :action, :workspace_id, :agent_groups,
                :additional_config, :grouped_visibility_options, :slack, :slack_send_as, :agent_group_ids, :groups_or_departments, :email_all_audience, :visible_to_workspace_ids

  validates :title, data_type: { rules: String, required: true }, on: :create
  validates :title, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :visible_from, presence: true, on: :create
  validates :visible_from, date_time: { allow_nil: false }, on: :update
  validates :title, data_type: { rules: String }, on: :update
  validates :send_email, data_type: { rules: 'Boolean' }
  validates :body_html, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_TEXT }
  validates :body_html, presence: true, on: :create
  validates_for_account :workspace_id, data_type: { rules: Integer, allow_nil: false }, mode: :itsm
  validates :group_ids, data_type:{ rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, if: -> { private_api? && group_ids.present? }
  validates :groups, data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, if: -> { groups.present? }
  validates :agent_groups, data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, if: -> { agent_groups.present? }
  validates_for_account :department_ids, data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, if: -> { private_api? && department_ids.present? }, mode: :itsm
  validates_for_account :departments, data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, if: -> { departments.present? }, mode: :itsm
  validates_for_account :grouped_visibility_options, :department_ids, :group_ids, :agent_group_ids, :agent_groups, :departments, :groups,  absence: true, unless: :grouped_visibility, on: :create, mode: :itsm
  validates_for_account :grouped_visibility_options, :department_ids, :group_ids, :agent_group_ids, :agent_groups, :departments, :groups,  absence: true, if: :visibility_is_not_grouped?, on: :update, mode: :itsm
  validates_for_account :grouped_visibility_options, :group_ids, :agent_group_ids, :agent_groups, :groups, :visible_to_workspace_ids, absence: true, unless: :grouped_visibility, on: :create, mode: :msp
  validates_for_account :grouped_visibility_options, :group_ids, :agent_group_ids, :agent_groups, :groups, :visible_to_workspace_ids, absence: true, if: :visibility_is_not_grouped?, on: :update, mode: :msp
  validates :visibility, custom_inclusion: { in: Itil::Announcement::VISIBILITY_BY_SYMBOL.keys.map { |key| key.to_s } }
  validates :visibility, presence: true, on: :create
  validates :grouped_visibility_options, custom_inclusion: { in: Itil::Announcement.grouped_visibility_options.keys, allow_nil: true }
  validates_for_account :group_and_department_validation, data_type: { rules: Array }, if: :grouped_visibility, mode: :itsm
  validates_for_account :group_and_workspace_ids_validation, data_type: { rules: Array }, if: :grouped_visibility, mode: :msp
  validate :date_format_validation
  validates :email_all_audience, data_type: { rules: 'Boolean', allow_nil: true }
  validates :additional_emails, data_type: { rules: Array, allow_nil: true }, array: { custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address' }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } }
  validates_for_account :slack, absence: { message: 'must be blank when Servicebot for slack is not integrated' }, unless: :slack_app_integrated?, on: :create, mode: :itsm
  validates_for_account :slack_send_as, data_type: { rules: String, allow_nil: true  }, custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address', allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }, mode: :itsm
  validates_for_account :visible_to_workspace_ids,  data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, if: :grouped_visibility, mode: :msp

  def initialize(request_params, item = nil, allow_string_param = false)
    self.skip_hash_params_for_parameters = ['slack']
    super
  end

  def slack_send_as
    @slack_send_as ||= (additional_config || {}).dig(:slack, :send_as)
  end

  def slack
    @slack ||= (additional_config || {}).dig(:slack)
  end

  def slack_app_integrated?
    Account.current.slack_app.present?
  end

  def grouped_visibility
    visibility == 'grouped_visibility'
  end

  def visibility_is_not_grouped?
    visibility && !grouped_visibility
  end

  def date_format_validation
    errors.add(:visible_from, :invalid_date_time_format) unless ((Date.xmlschema(visible_from) && (visible_from.include? 'T')) rescue false) if visible_from.present?
    errors.add(:visible_till, :invalid_date_time_format) unless ((Date.xmlschema(visible_till) && (visible_till.include? 'T')) rescue false) if visible_till.present?
  end

  def group_and_department_validation
    errors.add(:groups_or_departments, :element_must_be_present) if groups_and_departments_blank?
  end

  def group_and_workspace_ids_validation
    errors.add(:groups_or_visible_to_workspace_ids, :group_or_workspace_ids_must_be_present) if groups_and_visible_to_workspace_ids_blank?
  end

  def groups_and_visible_to_workspace_ids_blank?
    all_grouped_visibility_blank? && visible_to_workspace_ids.blank?
  end

  def groups_and_departments_blank?
    all_grouped_visibility_blank? && departments.blank? && department_ids.blank?
  end

  def all_grouped_visibility_blank?
    groups.blank? && agent_groups.blank? && group_ids.blank? && agent_group_ids.blank?
  end
end
