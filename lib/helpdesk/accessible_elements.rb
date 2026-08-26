module Helpdesk::AccessibleElements

  include HelpdeskAccessMethods

  ITEMS_TO_DISPLAY = 25
  RECENT_TEMPLATES = 10

  # Current User accessible_elements for both Ticket templates and Scenario automations.

  def fetch_templates(query:, recent_ids: nil, size: 300, excluded_ids: nil, use_limit: false, unescape_name: false)
    options = { model_hash: templ_asstn, query: query, id_data: recent_ids, temp_type: template_type,
                excluded_ids: excluded_ids }
    visible_elmts = accessible_records(options, size, 'raw_name', use_limit)
    visible_elmts = template_hash(visible_elmts, recent_ids, unescape_name) if visible_elmts.present?
    visible_elmts
  end

  def accessible_scenarios(workspace_id = nil)
    model_hash = {
      model: 'VARule',
      table: 'va_rules',
      asstn: 'scn_automations',
      name: 'ScenarioAutomation'
    }
    query = ''
    query = ['`va_rules`.`workspace_id` = ?', workspace_id] if workspace_id.present?
    if workspace_id.nil?
      workspace_ids = accessible_ws
      query = ['`va_rules`.`workspace_id` in (?)', workspace_ids] if workspace_ids.present?
    end
    accessible_records({model_hash: model_hash, query: query})
  end

  private

  def accessible_records(ops = {}, size = 200, sort = 'raw_name', use_limit = false)
    sort = nil if ops[:id_data]
    db_limit = size
    enclose = { load: ops[:model_hash][:name].constantize::INCLUDE_ASSOCIATIONS_BY_CLASS, size: size }
    visible_elmts = visible_records(ops, enclose, sort, db_limit, use_limit)
    visible_elmts = sort_records(visible_elmts, ops[:model_hash][:model], ops[:id_data]) if visible_elmts.present?
    visible_elmts
  end

  def visible_records(ops, enclose, sort, db_limit, use_limit = false)
    elements = accessible_from_es(ops[:model_hash][:name].constantize, enclose, get_visibility(ops), sort, ops[:id_data], ops[:temp_type], ops[:excluded_ids], use_limit)
    elements = accessible_elements(Account.current.send(ops[:model_hash][:asstn]),
                                   query_hash(ops[:model_hash][:model], ops[:model_hash][:table], ops[:query], []),
                                   use_limit ? db_limit : nil) if elements.nil?
    elements
  end

  def sort_records vis_elmts, model, recent
    vis_elmts.compact!
    vis_elmts.sort! { |a,b| a.name.downcase <=> b.name.downcase } if recent.nil?
    accessible_types(vis_elmts.map(&:id), model)
    vis_elmts
  end

  def accessible_types element_ids, model
    @access_types = Account.current.accesses.where(accessible_type: model,
      accessible_id: element_ids).pluck(:accessible_id, :access_type).to_h
  end

  def templ_asstn
    model, table, asstn  = "Itil::FormTemplate", "form_templates", "#{mod_name}_templates"
    {:model => model, :table => table, :asstn => asstn, :name => model}
  end

  def template_hash(visible_elmts, recent_ids, unescape_name)
    if recent_ids
      visible_elmts = visible_elmts.group_by(&:id)
      visible_elmts = recent_ids.map {|id| visible_elmts[id].first if visible_elmts[id]}
      visible_elmts.compact!
    end
    visible_elmts.map do |t|
      { name: visible_element_name(t.name, unescape_name), id: t.id, type: (@access_types[t.id] == Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]) ? 'personal' : 'shared' }.tap do |t_hash|
        t_hash[:workspace_id] = t.workspace_id
      end
    end
  end

  def visible_element_name(name, unescape_name)
    unescape_name ? CGI.unescapeHTML(name) : name
  end

  def get_visibility ops
    (ops[:model_hash][:model] == "Itil::FormTemplate") ? { :global_type => true, :user_type => false, :group_type => true } : default_visiblity
  end

end