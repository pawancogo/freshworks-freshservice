class TaggableEsUpdate < BaseWorker
  sidekiq_options queue: :tag_es
  def perform(args)
    account = Account.current
    if(args[:destroyed])
      tag_uses = Helpdesk::TagUse.where(tag_id: args[:tag_id])
      index_taggables(tag_uses)
      tag_uses.delete_all
    else
      tag = account.tags.find_by(id: args[:tag_id])
      return unless tag
      index_taggables(tag.tag_uses)
    end
  end
  
  private
    def index_taggables(tag_uses)
      tag_uses.preload(:taggable).where(:taggable_type => ['Helpdesk::Ticket','Solution::Article'].freeze).find_in_batches(batch_size: 500) do |taguse|
        taguse.map { |item| 
          item.taggable.generate_event_id
          item.taggable.send_to_esv2(true)
          item.taggable.send(:push_to_central_v2)
        }
      end
    end
end

