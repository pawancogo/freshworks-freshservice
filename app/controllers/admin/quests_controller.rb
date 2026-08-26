class Admin::QuestsController < Admin::AdminController
  include ModelControllerMethods
  include Va::AutomationHelper
	include Gamification::Quests::Constants
	include Gamification::Quests::Badges
  
  before_action { |c| c.requires_feature :gamification }
  before_action :validate_workspace
  before_action :set_filter_data, only: [ :create, :update ]
  before_action :load_config, only: [:new, :edit]

  def index
    redirect_back_or_default redirect_quest
  end

  def edit
    edit_data
  end

  def create
    if @quest.save
      flash[:notice] = t(:'flash.general.create.success', :human_name => human_name)
      redirect_back_or_default redirect_quest
    else
      load_config
      edit_data
      render :action => 'new'
    end  
  end

   def update
    if @quest.update(quest_params)
      flash[:notice] = t(:'flash.general.update.success', :human_name => human_name)
      redirect_back_or_default redirect_quest
    else
      load_config
      edit_data
      render :action => 'edit'
    end
  end

  def toggle
    @quest = all_scoper.find(params[:id])
    @quest.update_attribute(:active, !@quest.active)
  end

  protected

    def scoper
      Workspace.current.all_quests
    end
    alias_method :all_scoper, :scoper

    def set_filter_data
      @quest.filter_data = params[:filter_data].blank? ? [] : ActiveSupport::JSON.decode(params[:filter_data])
      @quest.quest_data = params[:quest_data].blank? ? [] : ActiveSupport::JSON.decode(params[:quest_data])
    end

    def edit_data
      @filter_input = ActiveSupport::JSON.encode @quest.actual_filter_data
      @quest_input = ActiveSupport::JSON.encode @quest.quest_data
      @badge_class = BADGES_BY_ID[@quest.badge_id]
    end

    def build_object #Some bug with build during new, so moved here from ModelControllerMethods
      @quest = params[:quest].nil? ? Quest.new : scoper.build(quest_params)
      @quest.workspace_id = Workspace.current.try(:display_id)
      @quest
    end

    def quest_params
      params.require(:quest).permit(:category, :badge_id, :points, :name, :description)
    end

    def load_config
      @op_types        = ActiveSupport::JSON.encode OPERATOR_TYPES
      @op_list         = ActiveSupport::JSON.encode Va::Constants.operator_list
      @available_badges = available_badges
      
      filter_hash = {
        :ticket   => add_custom_filters(ticket_filters),
        :solution => solution_filters
      } 
      quest_based_criteria = {
        :ticket => { :disp_name => "#{I18n.t("quests.resolve_ticket")} ", 
                        :input => ["questvalue","questtime"], :questtime => Hash[QUEST_TIME.map { |i| [i[3], I18n.t("quests.#{i[1]}")] }].sort },
        :solution=> { :disp_name => "#{I18n.t("quests.create_article")} ", 
                        :input => ["questvalue","questtime"], :questtime => Hash[QUEST_TIME.map { |i| [i[3], I18n.t("quests.#{i[1]}")] }].sort }
      }
      
      @criteria_defs = ActiveSupport::JSON.encode quest_based_criteria
      @filter_defs   = ActiveSupport::JSON.encode filter_hash
    end
    
    def available_badges #Nasty implementation, need to refactor - Shan
      used_up_badges = Workspace.current.all_quests.collect { |q| q.badge_id }
      BADGES.select { |b| !used_up_badges.include? b[:id] }
    end
    
    def ticket_filters
      [
        { :name => -1, :value => "#{I18n.t('click_to_select_filter')}" },
        { name: "priority", value: Helpdesk::TicketField.customised_labels_for_default_fields[:priority], domtype: "dropdown",
          choices: TicketConstants.priority_list.sort, operatortype: "choicelist" },
        { :name => "ticket_type", :value => t('ticket.type'), :domtype => "dropdown", 
          choices: Workspace.current.ticket_types_from_cache.collect { |c| [ c.value, c.value ] },
          operatortype: 'choicelist' },
        { name: "source", value: Helpdesk::TicketField.customised_labels_for_default_fields[:source], domtype: "dropdown",
          choices: Helpdesk::TicketSource.active_source_choices_by_id(current_account), operatortype: "choicelist" },
        { :name => "inbound_count", :value => I18n.t('quests.fcr'), :domtype => "blank_boolen" },
        { :name => "st_survey_rating", :value => I18n.t('quests.satisfaction'), :domtype => "dropdown", 
          :choices => Survey.survey_names.collect { |c| 
            [c[0],CGI.escapeHTML(c[1])]
          }, :operatortype => "choicelist" },
      ]
    end

    def add_custom_filters filter_hash
      Workspace.current.active_ticket_fields.all_custom_fields.each do |field|
        if ['custom_dropdown', 'custom_checkbox', 'custom_number', 'custom_decimal'].include?(field.field_type)
          filter_hash.push({
            :id => field.id,
            :name => field.name,
            :value => field.label,
            :field_type => field.field_type,
            domtype: field.field_type.eql?('nested_field') ? 'nested_field' : field.field_type_name,
            :choices =>  (field.field_type == "nested_field") ? field.nested_choices : field.picklist_values.collect { |c| [c.value, c.value ] },
            :action => "set_custom_field",
            :operatortype => CF_OPERATOR_TYPES.fetch(field.field_type, "text"),
            :nested_fields => nested_fields(field)
          })
        end
      end
      add_multi_select_filters(filter_hash)
      add_lookup_filters(filter_hash)
      filter_hash
    end

    def nested_fields ticket_field # possible dead code
      nestedfields = { :subcategory => "", :items => "" }
      if ticket_field.field_type == "nested_field"
        ticket_field.nested_ticket_fields.each do |field|
          nestedfields[(field.level == 2) ? :subcategory : :items] = { :name => field.field_name, :label => field.label }      
        end
      end
      nestedfields
    end
    
    def solution_filters
      [
        { :name => -1, :value => "#{I18n.t('click_to_select_filter')}" },
        { :name => "folder_id", :value => I18n.t('quests.solution_folder'), :domtype => "optgroup", 
          choices: Solution::Category.folder_names(Workspace.current).collect do |category|
            [CGI.escapeHTML(category[0]),category[1].collect{ |folder|
               [folder[0],CGI.escapeHTML(folder[1])]
              }]
            end, operatortype: 'choicelist' },
        { :name => "thumbs_up", :value => I18n.t('quests.solution_likes'), :domtype => "number", 
          :operatortype => 'greater' }
      ]
    end

  private

  def validate_workspace
    access_denied if Workspace.current.global_workspace?
  end

  def redirect_quest
    "/ws/#{Workspace.current.try(:display_id)}/admin/gamification#quests"
  end
end
