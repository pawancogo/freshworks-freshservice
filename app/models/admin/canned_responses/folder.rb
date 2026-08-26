class Admin::CannedResponses::Folder < ApplicationRecord
  self.primary_key = :id
  self.table_name =  "ca_folders"

  include ::UtilityConcerns::CentralService
  include Workspace::ModelMethods
  belongs_to_account

  has_many :canned_responses, class_name: 'Admin::CannedResponses::Response', foreign_key: "folder_id", dependent: :destroy

  belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id, inverse_of: :canned_response_folders

  attr_accessor :visible_responses_count
  validates_length_of :name, in: 3..240
  xss_sanitize  only: [:name], plain_sanitizer: [:name]
  validates :name, uniqueness: { scope: [:account_id, :workspace_id], case_sensitive: false }
  FOLDER_TYPE = [
    [:personal, "Personal", 100],
    [:default,  "General",  200],
    [:others,   "Custom",   300]
  ]

  FOLDER_TYPE_KEYS_BY_TOKEN = Hash[FOLDER_TYPE.map { |i| [i[0], i[2]] }]
  FOLDER_NAMES_BY_TOKEN     = Hash[FOLDER_TYPE.map { |i| [i[0], i[1]] }]
  FOLDER_NAMES_BY_TYPE = Hash[FOLDER_TYPE.map { |i| [i[2], i[1]] }]

  scope :accessible_for, lambda { |agent_user|
    select("ca_folders.*, available_responses_count")
    .joins("inner join (select folder_id, count(admin_canned_responses.id) as available_responses_count
      from admin_canned_responses
      INNER JOIN admin_user_accesses acc ON
      admin_canned_responses.account_id=#{agent_user.account_id} AND
      acc.accessible_id = admin_canned_responses.id AND
      acc.accessible_type = 'Admin::CannedResponses::Response' AND
      acc.account_id = admin_canned_responses.account_id
      LEFT JOIN agent_groups ON acc.group_id=agent_groups.group_id AND acc.account_id = agent_groups.account_id
      where acc.VISIBILITY=#{Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]} OR
      agent_groups.user_id=#{ agent_user.id} OR
      (acc.VISIBILITY=#{Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]} and 
      acc.user_id=#{ agent_user.id}) group by folder_id) as accessible_folders
      on `ca_folders`.id=accessible_folders.folder_id")
    .order(:folder_type)
  }

  scope :personal_folder, -> { where(folder_type: FOLDER_TYPE_KEYS_BY_TOKEN[:personal]) }

  scope :default_folder, -> { where(is_default: true) }

  before_save :set_folder_type
  before_destroy :confirm_destroy

  central_publishable central_target: :canned_response_folder, blueprint: Admin::CannedResponse::FolderBlueprint

  def personal?
    self.folder_type == FOLDER_TYPE_KEYS_BY_TOKEN[:personal]
  end

  def general?
    folder_type == FOLDER_TYPE_KEYS_BY_TOKEN[:default]
  end

  def display_name
    if is_default?
      return personal? ? I18n.t("canned_folders.Personal"): I18n.t("canned_folders.General")
    else
      return self.name
    end
  end

  protected

    def confirm_destroy
      if is_default?
        self.errors.add(:base,"Cannot delete default folder!!")
        throw(:abort)
      end
    end

  def set_folder_type
    self.folder_type = FOLDER_TYPE_KEYS_BY_TOKEN[:others] if self.folder_type.nil?
  end
end
