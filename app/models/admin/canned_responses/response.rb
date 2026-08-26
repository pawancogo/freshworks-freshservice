class Admin::CannedResponses::Response < ApplicationRecord
  include Admin::PlaceholderSyntaxHelper
  
  self.table_name =  "admin_canned_responses"    
  self.primary_key = :id
  
  include Mobile::Actions::CannedResponse
  include Search::ElasticSearchIndex
  include Helpdesk::Accessible::ElasticSearchMethods
  include ::SearchConcerns::EsIndex
  include ::UtilityConcerns::CentralService
  include Utils::Utf8::ValidateAttributes
  belongs_to_account

  validate_utf8_attrs attrs: [{ name: :content, field: :message }, { name: :content_html, field: :message }]

  has_many :shared_attachments, as: :shared_attachable, class_name: 'Helpdesk::SharedAttachment', dependent: :destroy

  has_many :attachments_sharable, through: :shared_attachments, source: :attachment

  #has_many :attachments_, class_name: 'Helpdesk::Attachment', through: :shared_attachments

  belongs_to :folder, class_name: "Admin::CannedResponses::Folder"
  belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id

  #Association retained to support post deployment migration for canned response in 5th Merge. Can be removed later.
  has_one :accessible, class_name: 'Admin::UserAccess', as: 'accessible', dependent: :destroy

  has_many :agent_groups, through: :accessible, foreign_key: "group_id", source: :group

  has_one :helpdesk_accessible, class_name: "Helpdesk::Access", as: 'accessible', dependent: :destroy

  accepts_nested_attributes_for :helpdesk_accessible

  delegate :groups, :users, :visible_to_me?, to: :helpdesk_accessible

  attr_accessor :visibility

  validates_length_of :title, in: 3..240
  validates_presence_of :folder_id
  before_validation :validate_title
  unhtml_it :content
  before_create :check_for_syntax
  before_update :check_for_syntax
  xss_sanitize only: [:content_html],  html_sanitize: [:content_html]
  xss_sanitize only: [:title], plain_sanitizer: [:title]

  scope :accessible_for, lambda { |user|
    joins("JOIN admin_user_accesses acc ON
      admin_canned_responses.account_id=#{user.account_id} AND
      acc.accessible_id = admin_canned_responses.id AND
      acc.accessible_type = 'Admin::CannedResponses::Response' AND
      acc.account_id = admin_canned_responses.account_id
      LEFT JOIN agent_groups ON
      acc.group_id=agent_groups.group_id AND acc.account_id = agent_groups.account_id")
    .where("acc.VISIBILITY=#{Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]} 
      OR agent_groups.user_id=#{user.id} OR
      (acc.VISIBILITY=#{Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]} and acc.user_id=#{user.id} )")
  }

  scope :only_me, lambda { |user|
    joins("JOIN helpdesk_accesses acc ON
      acc.accessible_id = admin_canned_responses.id AND
      acc.accessible_type = 'Admin::CannedResponses::Response' AND
      admin_canned_responses.account_id=#{user.account_id} AND
      acc.account_id = admin_canned_responses.account_id
      inner join user_accesses ON acc.id= user_accesses.access_id AND
      acc.account_id= user_accesses.account_id")
    .where("acc.access_type=#{Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]} AND 
      user_accesses.user_id=#{user.id}")
  }

  scope :folder_responses_by_title, lambda { |response|
    where(["admin_canned_responses.title=? and admin_canned_responses.folder_id=?", 
      response.title, response.folder_id])
  }

  INCLUDE_ASSOCIATIONS_BY_CLASS = {
    Admin::CannedResponses::Response => { include: [:folder, {helpdesk_accessible: [:group_accesses, :user_accesses]}, :workspace]}
  }

  central_publishable central_target: :canned_response, blueprint: Admin::CannedResponse::ResponseBlueprint

  def to_esv2_json
    only_parameters = [:account_id, :title, :folder_id]
    only_parameters << :workspace_id
    as_json(root: false,
            # tailored_json: true,
            methods: [:es_access_type, :es_group_accesses, :es_user_accesses],
            only: only_parameters
           ).to_json
  end

  def content_html
    value = read_attribute(:content_html)
    # NOTE: to support URL placeholders in redactor link tag, ex: <a href="{{ticket.public_url}}"
    value.present? ? value.gsub('%7B%7B', '{{').gsub('%7D%7D', '}}') : value
  end

  def validation_errors?
    # we show a warning state in canned card if error in template
    (Liquid::Template.parse(content) && false) rescue true
  end

  private

  def validate_title
    if (!visible_only_to_me? && (self.title_changed? || self.folder_id_changed?))
      response = Account.current.canned_responses.folder_responses_by_title(self)
      if (response.ids - [id]).any?
        self.errors.add(:base,I18n.t('canned_responses.errors.duplicate_title'))
        throw(:abort)
      end
      true
    end
    true
  end

  def check_for_syntax # to check if placeholer brackets are missed at end either single or double based on how Liquid::Template parses
    errors_in_placeholder = check_for_placeholder_syntax(content)
    return unless errors_in_placeholder.present?
    errors.add(:base, "#{I18n.t('canned_responses.errors.placeholder_in_creation')} <span class='hide placeholder-errors'>#{errors_in_placeholder.join(',')}</span>".html_safe)
    throw(:abort)
  end

  def visible_only_to_me?
    self.helpdesk_accessible.access_type == Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]
  end

end
