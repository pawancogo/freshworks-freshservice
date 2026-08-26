class Integrations::Mapper::GenericMapper
  include Integrations::AttachmentsHelper
  include Integrations::Jira::Helper

  def template_convert(from_entity, config, status_mapping = nil, convertion_type =  nil, mapper_name = nil)
    if convertion_type == :ours_to_theirs
        class_underscore_name = from_entity.class.model_name.param_key   # "helpdesk_note" "itil_problem"  "itil_change"  "itil_release"
        input_entity = {class_underscore_name => from_entity}
        note_body = "#{class_underscore_name}.body_text"
        # Itil doesn't support inline images as of this PR. Hence, restricting the changes to helpdesk_note
        if mapper_name == "add_comment_in_jira" && class_underscore_name == "helpdesk_note" && !@installed_app.nil? && !exclude_attachment?(@installed_app)
          body_text_with_attachment = resolve_inline_attachments(input_entity["helpdesk_note"].body_html)
          input_entity['note_body'] = body_text_with_attachment
          note_body = 'note_body'
        end
        match_string = status_mapping ? ( "{{#{class_underscore_name}.status_id}}" ) : ( ( mapper_name == "add_comment_in_jira" ) ? ( "Note added by {{#{class_underscore_name}.commenter.name}} in #{AppConfig["app_name"]}:\n {{#{note_body}}}\n" ) : ( "#{AppConfig["app_name"]} #{from_entity.class.name.demodulize} issue status changed to : {{#{class_underscore_name}.status}}"))
    else
       input_entity = from_entity.respond_to?(:attributes) ? from_entity.attributes : from_entity
       match_string = config[:value]
    end
    set_data = Liquid::Template.parse(match_string).render(input_entity)
  end

  def static_value(from_entity, config)
    config[:value]
  end

  def map_field(from_entity, config, status_mapping = nil, convertion_type = nil)
    set_data = self.template_convert(from_entity, config, status_mapping, convertion_type)
    if status_mapping && convertion_type
      if convertion_type == :theirs_to_ours
        set_data = status_mapping.key(set_data)
        set_data = set_data.to_i if set_data && set_data.is_a?(String) && !set_data.empty?
      elsif convertion_type == :ours_to_theirs
        set_data = status_mapping[set_data]
      end
    end
    set_data
  end

  private

  def modify_inline_text(text, image, attachment_name)
    text.gsub(image, " !#{attachment_name}! ")
  end
end
