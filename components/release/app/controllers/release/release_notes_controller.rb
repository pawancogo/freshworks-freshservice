class Release::ReleaseNotesController < Release::ApplicationController
  include Itil::ApiNotesConcern

  def self.wrap_params
    [:release_note, exclude: [], format: [:json, :multipart_form]].freeze
  end

  wrap_parameters(*wrap_params)

end 