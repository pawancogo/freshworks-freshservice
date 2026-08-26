# frozen_string_literal: true
class Helpdesk::TicketSource < Itil::FieldChoice 
  include RedisDisplayId::Enabler
  include ::UtilityConcerns::CentralService
  include Itil::SaveModelChanges
  include ::InstanceManagementConcerns::SandboxConcern
  include DataVersion::Model
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include Search::Association::Index
  
  BEGIN_CHOICE_ID = 1000
  #TODO: @Surya "Alerts" source can be removed from this list post the source intro into Prod
  RESERVED_SOURCES = %w(alerts freshdesk firehydrant)

  scope :ticket_sources, -> { where(field_type: FIELD_TYPE[:ticket_source]) }

  validates_length_of :value, in: 1..50
  validates_presence_of :value, message: I18n.t('source_name_presence')
  validates_uniqueness_of :value, scope: [:account_id, :field_type], message: I18n.t('source_name_uniqueness'), case_sensitive: false
  
  validate :validate_source_exclusion
  enable_redis_display_id key_proc: Proc.new {"#{$redis_namespace}:#{Redis::RedisKeys.key(:ticket_source_display_id, Account.current.id)}"}, 
                          column: :choice_id
                          
  after_commit :clear_ticket_sources_cache
  alias_attribute :title, :value
  populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.value) }
  
  central_publishable central_target: :ticket_source, blueprint: ::Ticket::TicketSourceBlueprint, on: [:create,:update]

  handle_sandbox_operation

  def trigger_sb_post_added
    trigger_sb_central_changes
    clear_ticket_sources_cache
    # redis_key will have be reset to be in sync with trigger
    redis_key = Redis::RedisKeys.key(:ticket_source_display_id, Account.current.id)
    RedisDisplayId.set(redis_key, get_max_display_id("choice_id"))
  end

  def trigger_sb_post_modified
    trigger_sb_central_changes
    clear_ticket_sources_cache
  end

  def trigger_sb_central_changes
    collect_model_changes_v2
    push_to_central_v2
  end

  def alerts?
    choice_id == TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts]
  end

  def knowledge_cue?
    choice_id == TicketConstants::SOURCE_KEYS_BY_TOKEN[:knowledge_cues]
  end

  def im_visibility
    false
  end

  def im_parent
    Account.current.ticket_source_field_from_cache
  end
  alias_method :im_dependency_root, :im_parent

  class << self
    
    def active_sources_key_by_name(account=Account.current)
      account.translated_ticket_sources.each_with_object({}) do |src,src_hash|
        src_hash[src[:choice_id]] = src[:name] if src[:visible]
      end
    end
    
    def sources_key_by_name(account=Account.current)
      account.translated_ticket_sources.each_with_object({}) do |src,src_hash|
        src_hash[src[:choice_id]] = src[:name]
      end
    end

    def active_source_choices_by_id(account=Account.current)
      account.translated_ticket_sources.each_with_object([]) do |src,src_arr|
        src_arr << [src[:choice_id],src[:name]] if src[:visible]
      end
    end

    def source_choices_by_id(account=Account.current)
      account.translated_ticket_sources.each_with_object([]) do |src,src_arr|
        src_arr << [src[:choice_id],src[:name]]
      end
    end

    def active_sources_by_id_value
      Account.current.translated_ticket_sources.select { |source| source[:visible] }.each_with_object([]) do |src, arr|
        arr << {id: src[:choice_id], value: src[:name]}
      end
    end

    def all_sources(translate = true)
      ticket_sources = translate ? Account.current.translated_ticket_sources : Account.current.ticket_sources_from_cache
      ticket_sources.each_with_object([]) do |src, arr|
        arr << { id: src[:choice_id], value: src[:value] || CGI.unescapeHTML(src[:name]), visible: src[:visible], internal_id: src[:id] }
      end
    end

    def default_sources(account = Account.current)
      account.ticket_sources_from_cache.select(&:default)
    end
  end
  
  private

  def api_name_scoper
    self.class.where(account_id: account_id, field_type: Itil::FieldChoice::FIELD_TYPE[:ticket_source])
  end

  def validate_source_exclusion #TODO: @Surya - Default check can be removed later
    errors.add(:base, I18n.t('reserved_source', :source_name => self.value)) if RESERVED_SOURCES.include?(value.downcase) && !self.default
  end

  def push_to_central_v2?
    @model_changes.present? && (@model_changes[:value].present? || @model_changes[:visible].present?)
  end

  def get_max_display_id(column)
    (self.class.where(default: false, field_type: Itil::FieldChoice::FIELD_TYPE[:ticket_source]).maximum(:choice_id) || BEGIN_CHOICE_ID) + 1 
  end
  
  def clear_ticket_sources_cache
    account.clear_ticket_sources_from_cache
    account.workspaces_from_cache.each do |workspace|
      workspace.clear_ticket_sources_from_cache
    end
  end
  
  def update_association_es?
    Ticket::Search::TicketSource.update_association?(self)
  end

  def custom_write_params
    @custom_write_params ||= Ticket::Search::TicketSource.fetch_custom_write_params(self)
  end

  def config_module_type
    'TicketSourceChoiceConfiguration'
  end
end
