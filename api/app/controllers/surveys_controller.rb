class SurveysController < ApiApplicationController
  include BusinessRules::FilterComponentHelper
  include SurveyConstants
  include Helpdesk::Utils::LocaleMethods

  skip_before_action :load_object, only: [:default_survey, :notification, :active_survey, :filter_component_source_data, :reorder, :show_survey_checkbox, :toggle_agent_survey]
  before_action :validate_params_v4, only: [:create, :update, :clone, :preview, :update_name, :update_state, :toggle_agent_survey]
  before_action :sanitize_params_v4, only: [:create, :update, :clone, :preview, :update_name]
  before_action :set_locale, :initialize_mod, only: [:filter_component_source_data]
  before_action :preview_validation, only: [:preview]
  before_action :build_object, only: [:create, :clone]

  def update
    assign_protected
    if @item.update(params[cname])
      render_survey_json(@item, view_name(:v4_show))
    else
      render_custom_errors
    end
  end

  def show
    super
    load_meta_data(@item.config.dig(:condition_data))
    render_survey_json(@item, view_name(:v4_show))
  end

  def index
    super
    render_survey_json(@items,view_name(:index))
  end

  def clone
    @item.user_id = current_user.id
    @item.active = true if params[cname].delete(:active)
    if @item.save
      update_followup_map(@item, params[:id])
      render_survey_json(@item, view_name(:v4_show), 201)
    else
      render_custom_errors
    end
  end

  def create
    assign_protected
    if @item.save
      render_survey_json(@item, view_name(:v4_show), 201)
    else
      render_custom_errors
    end
  end

  def active_survey
    @response_data = {active_survey: Survey.active.try(:name)}
    render "/response", status: 200
  end

  def default_survey
    render_view(SurveyBlueprint,params,200,{view: :default_survey_view,root: nil})
  end

  def notification
    render_view(SurveyBlueprint,params,200,{view: :notification_view,root: nil})
  end

  def response_count
    @response_data = {count: Survey.find(params[:id].to_i).results_count}
    render "/response", status: 200
  end

  def activate
    @item.active = true
    if @item.save
      render_data({ success: true })
    else
      render_custom_errors
    end
  end
  
  def deactivate
    @item.active = false
    if @item.save
      render_data({ success: true })
    else
      render_custom_errors
    end
  end

  def preview
    survey_result = SurveyResult.new
    data = params[cname][:config]
    data[:id] = params[:id] unless params[:id].eql?("new").freeze
    token = survey_result.generate_survey_token(true, data)
    preview_info = {config: params[cname][:config], title: params[cname][:name], token: token, to_email: current_user.email, user_name: current_user.name}
    SurveyPreview.send_with_sidekiq(:send_preview,  preview_info)
    render_data({ success: true })
  end

  def reorder
    new_pos = params[:reorderlist]
    scoper.each do |reorder_item|
    new_p = new_pos[reorder_item.id.to_s]
      if new_p.present? && reorder_item.position != new_p
        reorder_item.update_columns(position: new_p)
        set_survey_trigger_position(reorder_item, new_p) if current_account.itsm_csat_migration_sync?
      end
    end
    @response_data = {success: true, message: "update_success" }
    render '/response'
  end

  def update_state
    if params['state']
      @item.active = SurveyConstants::SURVEY_STATE[:active]
      @item.position = scoper.maximum(:position).to_i + 1
    else
      @item.active = SurveyConstants::SURVEY_STATE[:inactive]
      @item.position = nil
    end
    render_errors({message: I18n.t('js_translations.surveys.error.question_data')}, {code: "operation_not_allowed"}) and return if @item.active && !@item.valid_survey?
    if @item.save
      user_link = "<a href='/users/#{User.current.id}' target='blank'>#{User.current.name}</a>"
      @response_data = {success: true, message: "update_success", updated_by: user_link, updated_at: @item.updated_at}
      render '/response'
    else
      render_custom_errors(@item)
    end
  end

  def show_survey_checkbox
    ticket = current_account.tickets.find_by(display_id: params["ticket_id"])
    survey = Survey.matching_survey(ticket, Survey::SPECIFIC_EMAIL_RESPONSE)
    # survey = Account.current.csat_survey_serv? ? Csat::SurveyMatcher.call(action: :fetch_matched_survey, params: { evaluate_on: ticket, type: Survey::SPECIFIC_EMAIL_RESPONSE}) : Survey.matching_survey(ticket, Survey::SPECIFIC_EMAIL_RESPONSE)
    @response_data = { survey: survey }
    render '/response'
  end

  def update_name
    @item.name = params['name']
    if @item.save
      @response_data = {success: true, message: "update_success"}
      render '/response'
    else
      render_custom_errors(@item)
    end
  end

  def toggle_agent_survey
    current_account.toggle_agent_survey!
    render_data({ success: true })
  end

  private

  def scoper
    if !private_api? && params[:active].in?(["0","1"])
      return current_account.surveys.where(active: params[:active].to_i)
    end
    scope_name = (action != :index) ? 'ws_surveys' : 'surveys'
    Workspace.current.safe_send(scope_name).order(active: :desc).order_by_position
  end

  def set_survey_trigger_position(survey, new_position)
    survey_migrated_info = survey.config.dig(:survey_migrated_info)
    return if survey_migrated_info.blank?
    survey_trigger_id = survey_migrated_info[:survey_trigger_id]
    return if survey_trigger_id.blank?
    survey_trigger = Account.current.survey_triggers.find_by(id: survey_trigger_id)
    return unless survey_trigger
    survey_trigger.update_columns(position: new_position) if new_position.present?
  end

  def load_objects
    params_list = [:id, :name, :user_id, :send_while, :created_at, :updated_at, :active, :config, :position]
    params_list << :workspace_id
    super scoper.select(params_list).includes(:user).order('active desc, updated_at desc')
  end
  
  def paginate_items(items)
      is_array = !items.respond_to?(:scoped)
      paginated_items = items.paginate(paginate_options(is_array))
      next_page_exists = paginated_items.length > @per_page || paginated_items.next_page && is_array
      add_link_header(page: (page + 1)) if next_page_exists
      add_total_entries(paginated_items.total_entries)
      paginated_items[0..(@per_page - 1)] 
  end

  def add_total_entries(total_items)
      response.headers['X-Total-Count'] = total_items.to_s
  end

  def assign_protected
    @item.user_id = current_user.id
    @item.active = true if params[cname].delete(:active)
    @item.config = params[cname][:config]
    attachment_id = @item.config["thanks_img"]
    @item.thanks_img = Helpdesk::Attachment.find_by(id: attachment_id, account_id: Account.current.id) if attachment_id.present?
  end

  def preview_validation
    render_errors({message: I18n.t('js_translations.surveys.error.preview_msg')}, {code: "operation_not_allowed"}) and return unless @item.valid_survey?
  end

  def accessible_permit_keys
    return [:name, :link_text] if action.eql?(:create)
    [:name, :survey_trigger_event, :thanks_msg, :active, :survey_questions,
                    :rule_data, :csat_link_text, :link_text, :position, :config, :thanks_img,
                    :regulate_count, :regulate_expiry, :primary_question_id, :followup_map, :csat_link_question, :id, :state, :workspace_id, condition_data: {}]
  end

  def survey_questions_permit_keys
    [survey_questions: [:question, :question_type, :deleted, :position, :question_properties, survey_question_choices_permit_keys]]
  end

  def survey_question_choices_permit_keys
    [survey_question_choices: [:option, :position, :deleted, :emoticon, :rating]]
  end

  def validate_params_v4
    permit_params
    survey_validation = SurveyV4Validation.new(params[cname])
    render_errors(survey_validation.errors, survey_validation.error_options) and return unless survey_validation.valid?(action)
  end

  def sanitize_params_v4
    params[cname][:name] = sanitize(params[cname].delete(:name))
    params[cname][:config] ||= {}
    return if action.eql?(:create)
    cond_data = params[cname].delete(:condition_data)
    if cond_data.present?
      cond_data.each do |_, cond_val|
        cond_val.each do |arr_ele|
          arr_ele["value"] = sanitize(arr_ele["value"]) if arr_ele.dig("value").present? && arr_ele.dig("value").class.eql?(String)
        end
      end
    end
    params[cname][:config][:condition_data] = cond_data
    params[cname][:config][:rule_data] = sanitize_rule_data(params[cname].delete(:rule_data))
    params[cname][:config][:csat_link_text] = sanitize(params[cname].delete(:csat_link_text)) if params[cname][:csat_link_text]
    if params[cname][:csat_link_question].present?
      widget_ques_id = params[cname].delete(:csat_link_question)
      params[cname][:config][:csat_link_question] = widget_ques_id.to_i
    end
    params[cname][:config][:thanks_msg] = sanitize_thanks_msg(params[cname].delete(:thanks_msg)) if params[cname][:thanks_msg]
    params[cname][:config][:thanks_img] = params[cname].delete(:thanks_img)
    params[cname][:config][:regulate] = {}
    params[cname][:config][:regulate][:count] = params[cname].delete(:regulate_count)
    params[cname][:config][:regulate][:expiry] = params[cname].delete(:regulate_expiry)
    params[cname][:config][:primary_question_id] = params[cname].delete(:primary_question_id) if params[cname][:primary_question_id]
    params[cname][:config][:followup_map] = JSON.parse(params[cname].delete(:followup_map))&.transform_keys(&:to_i) if params[cname][:followup_map]
    params[cname][:send_while] = SurveyConstants::SURVEY_SEND_WHILE[params[cname].delete(:survey_trigger_event)]
    params[cname][:position] = scoper.maximum(:position).to_i + 1 if params[cname][:active]
    if current_account.itsm_csat_migration_sync?
      survey_migrated_info = @item.config.dig(:survey_migrated_info)
      params[cname][:config][:survey_migrated_info] = survey_migrated_info if survey_migrated_info.present?
    end
    sanitize_question_params
  end

  # rubocop:disable Metrics/CyclomaticComplexity
  # rubocop:disable Metrics/PerceivedComplexity
  def sanitize_question_params
    question_data = params[cname].delete(:survey_questions) || []
    question_data.each do |question|
      property_arr = []
      mandatory = question.delete(:mandatory) || false
      emoji_present = question.delete(:emoticon) || false
      score_present = question.delete(:score) || false
      property_arr << SurveyConstants::QUESTION_PROP[:mandatory] if mandatory.present? && mandatory.eql?(true)
      property_arr << SurveyConstants::QUESTION_PROP[:emoticon] if emoji_present.present? && emoji_present.eql?(true)
      property_arr << SurveyConstants::QUESTION_PROP[:score] if score_present.present? && score_present.eql?(true)
      question[:question_properties] = property_arr.map { |s| 2**s }.inject(0, :|)
      question[:survey_question_choices_attributes] = question.delete(:survey_question_choices) || []
    end
    params[cname][:survey_questions_attributes] = question_data || []
  end
  # rubocop:enable Metrics/CyclomaticComplexity
  # rubocop:enable Metrics/PerceivedComplexity

  def validate_filter_params
    params.permit(*SurveyConstants::INDEX_FIELDS, *ApiConstants::DEFAULT_INDEX_FIELDS)
    @filter = FilterValidation.new(params, nil, true)
    render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
  end

  def render_survey_json(item, view, status = 200)
    if @meta_data && action.eql?(:show)
      render_view(SurveyBlueprint, item, status, {view: view, root: :survey}.merge!(@meta_data))
    else
      render_view(SurveyBlueprint, item, status, {view: view, root: :survey})
    end
  end

  def view_name(view)
    private_api? ? :"private_#{view}_view" : :"public_#{view}_view"
  end

  def feature_name
    :surveys
  end

  def initialize_mod
    @modules = params[:modules]
    @label_hash = {}
    @modules.each do |mod|
      @label_hash[mod] = I18n.t("itil.field_template.#{mod}_fields")
    end
  end

  # [{"condition"=>[{"name"=>"1", "operator"=>"is", "value"=>"1"}], "action"=>[{"name"=>"hide", "value"=>"2"}]}]

  def sanitize_rule_data(rule_data)
    rule_data.each do |rule|
      condition = rule['condition'][0]
      condition['name'] = sanitize(condition['name']) if condition['name'].class.eql?(String)
      condition['operator'] = RULES_CONDITION_OPERATORS_BY_VALUE[condition['operator']]
      condition['value'] = sanitize(condition['value']) if condition['value'].class.eql?(String)
      rule['action'].each do |action|
        action['name'] = RULES_ACTION_OPERATORS_BY_VALUE[action['name']]
        action['value'] = sanitize(action['value']) if action['value'].class.eql?(String)
      end
    end
    rule_data
  end

  def sanitize(val)
    "#{CGI.unescapeHTML(RailsFullSanitizer.sanitize(val))}"
  end

  def sanitize_thanks_msg(val)
    Rails::Html::LinkSanitizer.new.sanitize(val)
  end

  # to update old survey question and choices ids in config while cloning
  def update_followup_map(cloned_survey, survey_id)
    config = cloned_survey.config
    primary_question_id = config.dig(:primary_question_id)
    followup_map = config.dig(:followup_map)
    rules = config.dig(:rule_data)
    widget_question = config.dig(:csat_link_question)
    return unless primary_question_id.present? || followup_map.present? || rules.present? || widget_question.present?
    original_survey = Account.current.surveys.find_by(id: survey_id)
    question_clone_map = {}
    choice_clone_map = {}
    original_survey.survey_questions.each do |q|
      new_q = cloned_survey.survey_questions.find_by(position: q.position)
      question_clone_map[q.id] = new_q.id
      choice_hash = {}
      q.survey_question_choices.each do |ch|
        new_ch = (q.question_type == SurveyConstants::QUESTION_TYPE_BY_VALUE['single_select']) ? new_q.survey_question_choices.find_by(position: ch.position) : new_q.survey_question_choices.find_by(option: ch.option)
        choice_hash[ch.id] = new_ch.id
      end
      choice_clone_map[new_q.id] = choice_hash
    end
    config[:csat_link_question] = question_clone_map[widget_question] if widget_question
    config[:primary_question_id] = question_clone_map[primary_question_id] if primary_question_id
    config[:followup_map] = followup_map.transform_values! { |v| question_clone_map[v] } if followup_map
    if rules.present?
      rules.each do |rule|
        actions = rule[:action]
        actions.each do |action|
          action_value = action.dig(:value)
          if action_value
            action[:value] = action_value.is_a?(Array) ? action_value.map { |a| question_clone_map[a.to_i]&.to_s } : question_clone_map[action_value.to_i]&.to_s
          end
        end
        conditions = rule[:condition]
        conditions.each do |condition|
          condition_name = condition.dig(:name)
          condition[:name] = question_clone_map[condition_name&.to_i]&.to_s if condition_name
          condition_value = condition.dig(:value)
          if condition_value
            condition[:value] = condition_value.is_a?(Array) ? condition_value.map { |v| choice_clone_map[condition[:name]&.to_i][v.to_i]&.to_s } : choice_clone_map[condition[:name]&.to_i][condition_value&.to_i]&.to_s
          end
        end
      end
      config[:rule_data] = rules
    end
    cloned_survey.config = config
    cloned_survey.save
  end

  def admin_module
    true
  end

  def permissible(workspace_id, permissible_workspace_ids)
    return super unless [:filter_component_source_data, :notification].include?(action)
    (workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) ? permissible_workspace_ids.present? : permissible_workspace_ids.include?(workspace_id)
  end
end
