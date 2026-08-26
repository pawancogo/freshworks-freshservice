# frozen_string_literal: true
class Helpdesk::CsatResponseController < ApplicationController

  def show
    respond_to do |format|
      format.html { render(partial: 'show') }
    end
  end
end
