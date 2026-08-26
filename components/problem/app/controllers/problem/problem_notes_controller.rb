# frozen_string_literal: true
class Problem::ProblemNotesController < Problem::ApplicationController
    include Itil::ApiNotesConcern
  def self.wrap_params
    [:problem_note, exclude: [], format: [:json, :multipart_form]].freeze
  end

  wrap_parameters(*wrap_params)
end
