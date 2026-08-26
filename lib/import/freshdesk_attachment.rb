class Import::FreshdeskAttachment
  
  attr_accessor :id , :attach_url , :model, :account, :username, :password
  def initialize(parameters={})
    self.id = parameters[:item_id]
    self.attach_url = parameters[:attachment_url]
    self.model = parameters[:model].to_sym
    self.account = Account.current
    self.username = parameters[:username]
    self.password = parameters[:password]
  end
  
  def perform
    @item = nil
    case model    
      when :ticket
        @item = account.tickets.find(id)
      when :note
        @item = account.notes.find(id)
      when :post
        @item = account.posts.find(id)
      when :article
        @item = account.solution_articles.find(id)
    end
    if @item
     begin
        filename = File.basename(URI.parse(attach_url).path)
        file = RemoteFile.new(attach_url, nil, nil,filename)
        attachment = @item.attachments.build(:content => file , :description => "", :account_id => @item.account_id)
        @item.update_es_index if attachment.save!
      rescue => e
        NewRelic::Agent.notice_error(e)
      ensure
        if file
          file.unlink_open_uri if file.open_uri_path
          file.close
          file.unlink
        end
      end
    end
  end
end