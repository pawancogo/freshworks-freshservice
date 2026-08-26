module Itil::ApiChildObjectHelper
  include Itil::ApiChildObjectConstants

  def load_parent_meta
    @parent_type = params[:type].humanize.split.join("/").classify
    @parent_association = PARENT_MAPPING[params[:type]]
    parent_name = @parent_association.to_s.singularize
    @parent_attr = params[:type].eql?("itil_changes") ? parent_name.gsub("itil_", '').concat("_id").to_sym : parent_name.concat("_id").to_sym
  end

  def load_parent_object
    @parent = current_account.safe_send(@parent_association).find_by(display_id: params[@parent_attr]) || load_parent_archived_object
    log_and_render_404 unless @parent
    @parent
  end

  def load_parent_archived_object
    return unless current_account.ticket_archival? && Archival::ArchivalConstants::ARCHIVAL_ASSOCIATION_MAPPING[@parent_association.to_sym]
    archived_ticket = current_account.safe_send(Archival::ArchivalConstants::ARCHIVAL_ASSOCIATION_MAPPING[@parent_association.to_sym]).find_by(display_id: params[@parent_attr])
    render_request_error(:cant_perform_action_on_archived_ticket, 403) if archived_ticket && !load_archive_supported_actions.include?(action)
    archived_ticket
    # Helpdesk::Archived::Ticket.get_dummy_archived_object(archived_entry) if archived_entry
  end

  def validate_timestamps
    notes_delegator = Itil::ApiNotesDelegator.new(@item, parent: @parent)
    render_errors(notes_delegator.errors, notes_delegator.error_options) unless notes_delegator.valid?
  end

  def check_privilege
    return if !super || (create? && !load_parent_object)
    verify_itil_permission(@parent, @parent.class.name.demodulize.downcase) if @parent
  end

  def after_load_object
    return false if @parent
    check_agent if update? || destroy?
    no_param_route = NO_PARAM_ROUTES
    (render_request_error :no_content_required, 400) if no_param_route.include?(action_name) && params[cname].present?
  end

  def check_agent
    render_request_error(:access_denied, 403) if @item.user&.customer?
  end

  def valid_content_type?
    return true if super
    allowed_content_types = ALLOWED_CONTENT_TYPE_FOR_ACTION[action_name.to_sym] || [:json]
    allowed_content_types.include?(request.content_mime_type.ref)
  end

  def verify_itil_permission(item, mod)
    render_request_error(:access_denied, 403) unless item && api_current_user && api_current_user.safe_send("has_#{mod}_permission?", item)
  end

  private

  def sanitize_helper(fields)
    fields.each do |key, value|
      if params[cname][value].present?
        params[cname][key] = Helpdesk::HtmlSanitizer.clean(params[cname][value])
        params[cname][(key.to_s.gsub("_html", '').to_sym)] = RailsFullSanitizer.sanitize(params[cname][value])
      end
      params[cname][key] = params[cname].delete(value) if params[value].present?
    end
  end
end
