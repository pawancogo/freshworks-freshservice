class Helpdesk::VisitorController < ApplicationController
  before_action :set_selected_tab
  
  def index 
    puts "Visitor Index called..."
  end

  private
    def set_selected_tab
      @selected_tab = :dashboard
    end
end
