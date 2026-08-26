class Import::Attachment

  include Import::Constants
  include Import::CommonFunctions

  attr_accessor :id, :attach_url, :model, :account, :username, :password, :filename, :source, :attachment_limit
  def initialize(parameters={})
    self.id = parameters[:item_id]
    self.attach_url = parameters[:attachment_url]
    self.model = parameters[:model].to_sym
    self.account = Account.current
    self.username = parameters[:username]
    self.password = parameters[:password]
    self.filename = parameters[:filename]
    self.source   = parameters[:source]
    self.attachment_limit = parameters[:attachment_limit]
    set_current_context(parameters[:workspace_name])

  end
  
  def perform
    @item = nil
    @parent = nil
    case model    
      when :ticket
        @item = @current_context.tickets.find(id)
      when :note
        @item = account.notes.find(id)
      when :post
        @item = account.posts.find(id)
      when :article
        @item = @current_context.solution_articles.find(id)
      when :problem
        @item = @current_context.problems.find(id)
      when :change
        @item = @current_context.itil_changes.find(id)
      when :release
        @item = @current_context.releases.find(id)
      when :problem_impact, :problem_cause, :problem_symptom
        problem = @current_context.problems.find(id)
        @item = eval("problem.#{model.to_s}")
        @parent = problem
      when :change_impact,:change_reason,:change_plan,:backout_plan
        change = @current_context.itil_changes.find(id)
        @item = eval("change.#{model.to_s}")
        @parent = change
      when :build_plan,:test_plan
        release = @current_context.releases.find(id)
        @item = eval("release.#{model.to_s}")
        @parent = release
      when :itil_note
         @item = account.itil_notes.find(id)      
    end
    if @item
     begin
        create_attachment  
      rescue Timeout::Error => ex
        raise Timeout::Error, "Timeout on attachment import for #{model} with id #{@item.id}"
      rescue => e
        FsLogger.import("Attachment Import Failed due to #{e.message} for #{model} with id #{@item.id}")
        NewRelic::Agent.notice_error(e)
      ensure
        if @file
          @file.unlink_open_uri if @file.open_uri_path
          @file.close
          @file.unlink
        end
      end
    end
    BaseRedis::SpamWatcher.incr_value_of_hash_key(import_status_hash(source), 'attachments_completed')
  end

  def create_attachment
    begin
      self.filename ||= (File.basename(URI.parse(attach_url).path) if attach_url.include? "cdn.freshdesk.com".freeze)
      self.username = nil if username.blank?
      self.password = nil if password.blank?
      @attach_url ||= attach_url
      Timeout.timeout(MAX_TIMEOUT_FOR_ATTACHMENT) do
        @file = RemoteFile.new(@attach_url, username, password, filename)
      rescue URI::InvalidURIError # If bad URI(is not URI?)
        @attach_url = Addressable::URI.parse(Addressable::URI.encode(@attach_url))
        @file = RemoteFile.new(@attach_url, username, password, filename)
      end
      attachment = @item.attachments.build({:content => @file , :description => "", :account_id => @item.account_id}, {:attachment_limit => attachment_limit})
      # FilenameCleaner in Paperclip (kt-paperclip gem) sanitizes the filename by replacing special characters like spaces with underscores for security and filesystem compatibility.
      # setting the content_file_name to the original filename to preserve original filenames
      # so that during delta migrations we can avoid duplicate attachments
      attachment.content_file_name = @file.original_filename
      if attachment.save!
        send_to_esv2_and_central
        if model == :article
          begin
            update_solution_article_version
          rescue => e
            FsLogger.import(
              "SolutionArticleVersion failed article_id=#{@item.id} attachment_id=#{attachment.id} source=#{source} error=#{e.message}"
            )
            NewRelic::Agent.notice_error(e)
          end
        end
      end
    rescue OpenURI::HTTPError => http_error
      ws_error_message = fs_esm_enabled?(source) ? " for workspace with name #{@current_context.name}" : ''
      FsLogger.import("Attachment Import Failed due to #{http_error.message} for #{model} with id #{@item.id} #{ws_error_message}")
      if !source.eql?("csv".freeze) && ["403 Forbidden","400 Bad Request"].include?(http_error.message)
        unless BaseRedis::SpamWatcher.get_value_from_hash_key(import_status_hash(source), "import_attachment_expired")
          BaseRedis::SpamWatcher.add_to_hash(import_status_hash(source), "import_attachment_expired", http_error.message + ws_error_message)
          clear_import_queues(@item.account_id , false)
        end
      else
        BaseRedis::SpamWatcher.add_to_hash(import_status_hash(source), "import_attachment_failed", http_error.message + ws_error_message) unless BaseRedis::SpamWatcher.get_value_from_hash_key(import_status_hash(source), "import_attachment_failed")
      end
    end
  end

  private

  def send_to_esv2_and_central
    entity = @parent || @item
    entity.event_uuid = entity.generate_event_id
    @item.update_es_index
    entity.safe_send(:push_to_central_v2)
  end

  # Under a row lock, set version attachment ids from article.attachments so parallel imports stay consistent.
  def update_solution_article_version
    version = @item.current_version
    return unless version

    version.with_lock do
      version.reload
      target_ids = @item.attachments.reload.ids
      current_ids = Array(version.attachment_ids).map(&:to_i)
      next if (current_ids - target_ids).empty? && (target_ids - current_ids).empty?

      version.additional_data = { attachments: target_ids }
      version.save!
    end
  end
end