# encoding: utf-8
class Helpdesk::Activity < ApplicationRecord
  include Catalog::Multilingual::TranslationsHelper

  self.table_name =  "helpdesk_activities"
  self.primary_key = :id
  
  belongs_to_account
  
  serialize :activity_data

  #belongs_to :account
  belongs_to :user, -> { select('id, name, string_uc02, email, helpdesk_agent, time_zone, updated_at, string_uc05, job_title, phone, mobile, deleted, delta, vip_user') }
  belongs_to :notable, polymorphic: true
  
  validates_presence_of :description, :notable_id, :user_id
  
  before_create :set_short_descr
  
  
  # unnecessary lambda exec - can be removed in favor of newest_first 
  # account_id will automatically be added by Account.current
  scope :freshest, lambda { |account|
    where(["helpdesk_activities.account_id = ? ", account]).order("helpdesk_activities.id DESC")
  }

  scope :activity_since, lambda { |id|
    where(["helpdesk_activities.id > ? ", id]).order("helpdesk_activities.id DESC")
  }

  scope :activity_before, lambda { | activity_id|
    where(["helpdesk_activities.id < ?", activity_id]).order("helpdesk_activities.id DESC")
  }

  # supported by AR by default
  # scope :limit, lambda { |num| { limit: num } }

  scope :newest_first, -> { order("helpdesk_activities.account_id, helpdesk_activities.id DESC") }

  scope :permissible , lambda { |user|
    joins(send(:get_join, user)).where(send(:agent_permission ,user)).includes(:user)
  }

  PRIVILEGE_AND_MODULE = { 
    view_problems: "'Itil::Problem'", 
    view_changes: "'Itil::Change'", 
    view_releases: "'Itil::Release'", 
    view_ci: "'Cmdb::ConfigItem'",
    view_solutions: "'Solution::Article'", 
    view_contracts: "'Cmdb::Contract'",
    view_projects: "'Project'"  
  }
  
  MODULE_AND_FEATURE = {
    "'Itil::Problem'" => :itil_modules,
    "'Itil::Change'" => :itil_modules,
    "'Itil::Release'" => :itil_modules,
    "'Cmdb::ConfigItem'" => :cmdb,
    "'Solution::Article'" => :open_solutions,
    "'Cmdb::Contract'" => :contract,
    "'Project'" => :project
  }

  def activity_data(translations_cache = {})
    read_attribute(:activity_data).tap do |data|
      if Itil::ItTask.permissible_taskable_types.include?(notable_type) && (status_name = data.dig('status_name'))
        data['status_name'] = Itil::ItTask.translate_value(status_name)
      elsif data.dig(:stage).present? && data.dig(:item_id).present?
        data[:item_name] = get_item_translated_value(data.dig(:item_id), data.dig(:item_name), translations_cache)
      end
    end
  end
  
  def self.get_non_permitted_itil_types(user)
      # This block will skip all the unprivileged modules
      skippable_itil_types = Set.new
      PRIVILEGE_AND_MODULE.each { |privilege, itil_module| skippable_itil_types << itil_module unless user.privilege?(privilege) }

      # This block will skip all the restricted modules
      if user.agent?
        CommonConstants::ITIL_MODULES.each do |mod| 
          skippable_itil_types << "'Itil::#{mod.to_s.titleize}'" unless user.agent.send("all_#{mod}s_permission")
        end
      end
      skippable_itil_types
    end

  # Reverting back to the old code as it is handling results optimally. 
  def self.agent_permission user
    cur_account = Account.current
    skip_notable_types = [ "'Helpdesk::Ticket'" ]
    skip_itil_notable_types = []
    PRIVILEGE_AND_MODULE.each do |privilege, itil_module| 
      module_feature = MODULE_AND_FEATURE[itil_module]
      skip_itil_notable_types << itil_module if !cur_account.portal_config?(module_feature) || !user.privilege?(privilege)
    end
    skip_itil_notable_types << "'Itil::ItTask'" if skip_itil_notable_types.include?("'Project'") # exclude Project Tasks

    CommonConstants::ITIL_MODULES.each { |mod|  skip_itil_notable_types << "'Itil::#{mod.to_s.titleize}'" unless user.agent.send("all_#{mod}s_permission") } if user.agent?

    skip_itil_notable_types.uniq!
    skip_notable_types = skip_notable_types.concat(skip_itil_notable_types).join(",")
    skip_itil_notable_types = skip_itil_notable_types.join(",")

    if user.agent?
      query_clause = "(helpdesk_activities.notable_type NOT IN (#{skip_notable_types}))"
      query = "#{query_clause}"
      ticket_query = Workspace::PermissibleQuery::Tickets.build(user)
      query = query + " OR #{ticket_query}" if ticket_query.present?
      CommonConstants::ITIL_MODULES.each do |mod|
        mod_query = Workspace::PermissibleQuery::Pcr.build(user, mod, CommonConstants::VIEW_PRIVILEGE_MAPPING[mod])
        query = query + " OR #{mod_query}" if mod_query.present?
      end
      ["#{query}"]
    else
      ["(helpdesk_activities.notable_type NOT IN (#{skip_itil_notable_types})) AND (helpdesk_tickets.requester_id=?)" , user.id]
    end
  end

  def self.get_join(user)
    join = "LEFT JOIN `helpdesk_tickets` ON helpdesk_activities.notable_id = helpdesk_tickets.id 
      AND helpdesk_activities.account_id = helpdesk_tickets.account_id AND notable_type = 'Helpdesk::Ticket'"
    return join unless user.agent?
    join.concat(" LEFT JOIN `itil_changes` ON helpdesk_activities.notable_id = itil_changes.id
      AND helpdesk_activities.account_id = itil_changes.account_id AND notable_type = 'Itil::Change'")
    join.concat(" LEFT JOIN `itil_problems` ON helpdesk_activities.notable_id = itil_problems.id
      AND helpdesk_activities.account_id = itil_problems.account_id AND notable_type = 'Itil::Problem'")
    join.concat(" LEFT JOIN `itil_releases` ON helpdesk_activities.notable_id = itil_releases.id
      AND helpdesk_activities.account_id = itil_releases.account_id AND notable_type = 'Itil::Release'")
    join
  end

  def ticket_activity_type
    #Getting the Activity type ( Eg: activities.tickets.status_change.long ) to just "status_change"
    /department_updated/.match(description) ? "department_updated" : description.chomp('.long').gsub('activities.tickets.','')
  end

  def activity_type
    description.split('.')[1]
  end

  def ticket?
    activity_type == 'tickets'
  end

  def note?
    ticket_activity_type.start_with?('conversation.')
  end

  def note
    return Helpdesk::Note.find(note_id) if note?
  end

  def note_id
    key = activity_data["eval_args"].keys.first
    return activity_data['eval_args'][key][1]['comment_id']
  end

  private
    def set_short_descr
      self.short_descr ||= description
    end

end
