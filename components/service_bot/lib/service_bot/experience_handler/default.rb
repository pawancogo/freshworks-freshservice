# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Default
  def initialize(params:)
    @params = params
  end

  def call
    return ServiceBot::ExperienceHandler::Gchat::ResponseWrapper.wrap({}) if @params[:channel_type].to_s.casecmp?('GCHAT')

    {}
  end
end
