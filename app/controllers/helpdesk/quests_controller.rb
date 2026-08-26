class Helpdesk::QuestsController < ApplicationController
  include PathHelper

  before_action :redirect_to_ember_quest
  skip_before_action :check_account_restriction, only: [:active]
  before_action { |c| c.requires_feature :gamification }
  before_action :check_gamification_enabled


  before_action :set_selected_tab
  
  helper Helpdesk::QuestsHelper
  include Gamification::GamificationUtil

  # :nocov:
  # After ember, this code was not used in any place, so we put it here to avoid any coverage.
  def index
    @quests = scoper
    @user_acheived_quests = current_user.achieved_quests.where(quest_id: @quests.map(&:id)).pluck(:quest_id)
    if request.xhr? and !pjax_request?
      render :partial => "quest", :collection => @quests
    end
  end

  def active
    render :layout => false
  end

  def unachieved
    @quests = unachieved_scoper
    if request.xhr? and !pjax_request?
      render :partial => "quest", :collection => @quests
    end
  end

  private
  	def scoper
  	  current_account.quests
  	end
  	
  	def unachieved_scoper
  	  scoper.available(current_user)
  	end

	  def set_selected_tab
      @selected_tab = :dashboard
    end
    # :nocov:

    def check_gamification_enabled
      if !gamification_feature?(current_account)
        render body: "Unauthorized Access", status: :unauthorized
      end
    end

  def redirect_to_ember_quest
    redirect_to Ember::PathConstants::QUEST_PATH
  end
end
