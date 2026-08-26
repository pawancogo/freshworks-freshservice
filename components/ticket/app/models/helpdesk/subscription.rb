class Helpdesk::Subscription < ApplicationRecord

  include ::SearchConcerns::Esv2CentralSync
  include ::UtilityConcerns::CentralService

  self.table_name =  :helpdesk_subscriptions
  self.primary_key = :id

  TICKET_SHARED_TYPES = { watcher: 1, sharer: 2}

  belongs_to_account
  belongs_to :ticket, class_name: "Helpdesk::Ticket"

  belongs_to :user

  validates_uniqueness_of :ticket_id, scope: [:account_id, :user_id, :share_type]
  validates_numericality_of :ticket_id, :user_id
  
  central_publishable central_target: :ticket, blueprint: ::Ticket::TicketBlueprint

  scope :latest, -> { order("created_at desc") }

  scope :tkt_watchers, -> { where(share_type: TICKET_SHARED_TYPES[:watcher]) }

  scope :tkt_sharers, -> { where(share_type: TICKET_SHARED_TYPES[:sharer]) }

  after_commit :update_ticket_es_index

  def system_changes= value
    @system_changes = value
  end

  private

    def collect_model_changes
      begin
        return if @system_changes
        operation = transaction_include_any_action?([:create]) ? :added : :removed
        assoc_type = share_type.eql?(TICKET_SHARED_TYPES[:sharer]) ? :sharers : :watchers
        @central_changes = {
          assoc_type => {
            operation => [
              {
                id: user_id,
                name: user.name
              }
            ]
          }
        }
      rescue => e
        NewRelic::Agent.notice_error(e)
        @central_changes = nil
      end
    end

    def central_v2_operation
      :update
    end

    def update_ticket_es_index
      ticket.update_es_index(true) unless self.destroyed_by_association
    end

    def push_to_central_v2
      collect_model_changes if share_type.eql?(TICKET_SHARED_TYPES[:sharer]) || destroyed?
      params = ticket.collect_properties_v2
      params[:central_changes][:model_changes] = @central_changes
      super(params)
    end

    def push_to_central_v2?
      return false if destroyed_by_association
      true
    end
    
end
