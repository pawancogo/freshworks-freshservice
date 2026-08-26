# frozen_string_literal: true

module CloudFilesHelper

  COMPARE_CNAME_MODULES = ["change", "change_template"]

  def associate_attachments object, params, scoper=:attachments
    params[nscname].delete("attachments") if((params[nscname]["attachments"] rescue nil) && !(request.user_agent =~ /Native_Android/))
    keys = params.keys.grep /#{attachment_keys_to_grep}/
    keys.each do |key|
      attachment = Account.current.public_send(scoper).standalone.find(params[key].to_i) rescue nil
      link_attachment(attachment, object)
    end
  end

  def associate_itil_attachments object, params
    associate_attachments object, params, :itil_attachments
  end

  def associate_shared_attachments object, params
    keys = params.keys.grep /_file/
    keys.each do |key|
      attachment = Account.current.attachments.find(params[key].to_i) rescue nil
      shared_attachment = attachment.shared_attachments.standalone.first rescue nil
      if shared_attachment && shared_attachment.shared_attachable_id.nil?
        object.shared_attachments << shared_attachment
      end
    end
  end

  def associate_nest_attachments nest_object, params, association
    keys = params.keys.grep /#{association}_file/
    keys.each do |key|
      attachment = current_account.attachments.standalone.find(params[key]) rescue nil
      if attachment && attachment.attachable_id.nil?
        nest_object.validate_attachment_size({content: attachment.content})
        nest_object.attachments << attachment
      end
    end
  end

  def build_cloud_files attachment,model=nil
    attachment = decode_attachment(attachment) unless ParamsHelper.hash_like?(attachment)
    unless attachment["id"].nil?
      draft_record = current_account.cloud_files.where(id: attachment["id"]) 
      model.cloud_files << draft_record
      return nil
    else
      decoded_url = decode_url(attachment)
      application_id = Integrations::Application.find_by(name: attachment['provider']).id
      return { url: decoded_url, filename: attachment['name'], application_id: application_id }
    end
  end

  def attachment_builder model,normal_attachments,cloud_files_attachments
    skip_virus_scan = true if defined?(action_name) && action_name.to_s.eql?("forward")
    build_cloud_files_attachments(model,cloud_files_attachments) if model.respond_to?(:cloud_files)
    build_normal_attachments(model, normal_attachments, skip_virus_scan) if model.respond_to?(:attachments)
    return model
  end

  def build_normal_attachments(model, attachments, skip_virus_scan = false)
    (attachments || []).each do |attach|
      next unless(attach[:resource] || attach[:bytes])
      attachment = model.attachments.build(build_params_for_attachment(attach))
      attachment.skip_virus_detection = true if skip_virus_scan
      if attach[:resource].instance_variable_defined?("@base_uri")
        attachment_unescaping_enabled = Account.current.attachment_unescaping_enabled?
        attachment.content_file_name = CGI.unescape(attach[:resource].instance_variable_get("@base_uri").path.split('/').last) if attachment_unescaping_enabled && attachment_unescaping_enabled.to_bool
      end
      attachment.save
    end
  end

  def build_cloud_files_attachments model,attachments
    (attachments || []).each do |attachment_json|
      insertion_required = build_cloud_files(attachment_json,model)
      model.cloud_files.build(insertion_required) unless insertion_required.nil?
    end
  end


  def build_params_for_attachment attachment
    if attachment[:resource]
      {:content => attachment[:resource], :description => attachment[:description] }
    else
      data_f = StringIO.new(Base64.decode64(attachment[:bytes]))
      paperclip_obj = Paperclip::StringioAdapter.new(data_f)
      paperclip_obj.original_filename = attachment[:filename]
      {:content => paperclip_obj}
    end
  end

  # If model is passed, attachment would be linked with that model instead of @item.
  # model would be child association models i.e., default and custom planning fields.
  def build_attachments_from_shared_attachments(attachments, model = @item)
    Account.current.attachments.where(id: attachments).each do |attachment|
      model.attachments.build(content: attachment.content)
    end
  end

  def associate_channel_attachment(attachment, attachable_type, attachable_id)
    return if attachment.blank? || attachment.attachable_id.present?

    attachment.update(
      attachable_type: attachable_type,
      attachable_id: attachable_id
    )
  end

  # Creates standalone attachments from uploaded files and returns their IDs.
  def build_custom_field_attachments(uploaded_files)
    Array(uploaded_files).filter_map do |file|
      next unless file.respond_to?(:original_filename)

      # Build attachment through Account association
      attachment = Account.current.attachments.build(
        build_params_for_attachment({ resource: file })
      )
      # Explicitly set attachable_type for standalone
      attachment.attachable_type = Helpdesk::Attachment::STANDALONE_ATTACHMENT_TYPE
      # Skip account-level extension validation - field-level validation already verified allowed types
      attachment.skip_file_type_validation = true

      # URI unescaping (same pattern as build_normal_attachments)
      if file.instance_variable_defined?("@base_uri")
        attachment_unescaping_enabled = Account.current.attachment_unescaping_enabled?
        attachment.content_file_name = CGI.unescape(file.instance_variable_get("@base_uri").path.split('/').last) if attachment_unescaping_enabled && attachment_unescaping_enabled.to_bool
      end

      if attachment.save
        attachment.id
      else
        Rails.logger.error("Failed to save standalone attachment: #{attachment.errors.full_messages.join(', ')}")
        nil
      end
    end
  end

  private

  def attachment_keys_to_grep
    ((!params[:skip_cname_check]) && cname && COMPARE_CNAME_MODULES.include?(cname) rescue nil) ? "#{cname}_file" : "_file"
  end

  #using this method for linking attachments to attachable before attachable save happens. Moved this method out to be used for API V2
  def link_attachment(attachment, object)
    if attachment && attachment.attachable_id.nil?
      object.validate_attachment_size({content: attachment.content})
      object.attachments << attachment
    end
  end

  def decode_url(attachment)
    attachment['link'] || attachment['attachment_url']
  end

  def decode_attachment(attachment)
    ActiveSupport::JSON.decode attachment
  end

end